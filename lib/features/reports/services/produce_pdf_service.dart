import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:nepali_utils/nepali_utils.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery_item.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_merchant.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_payment_installment.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_payment_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_settlement.dart';

/// PDF Generation Service for Produce Management.
///
/// REUSES the application's existing offline Unicode Devanagari font caching.
/// INVARIANTS:
/// - Strictly read-only: never modifies any database state.
/// - Keeps different units strictly separate in quantity totals (never sums different units together).
/// - Supports both English and Nepali Devanagari text.
/// - Supports Nepali Bikram Sambat (BS) and Gregorian (AD) dates.
class ProducePdfService {
  static pw.Font? _cachedRegularFont;
  static pw.Font? _cachedBoldFont;

  /// Loads and caches Noto Sans Devanagari fonts offline.
  static Future<void> loadFonts() async {
    if (_cachedRegularFont != null && _cachedBoldFont != null) return;

    try {
      final regularData =
          await rootBundle.load('assets/fonts/NotoSansDevanagari-Regular.ttf');
      final boldData =
          await rootBundle.load('assets/fonts/NotoSansDevanagari-Bold.ttf');
      _cachedRegularFont = pw.Font.ttf(regularData);
      _cachedBoldFont = pw.Font.ttf(boldData);
      return;
    } catch (_) {}

    try {
      final regularFile = File('assets/fonts/NotoSansDevanagari-Regular.ttf');
      final boldFile = File('assets/fonts/NotoSansDevanagari-Bold.ttf');
      if (regularFile.existsSync() && boldFile.existsSync()) {
        final regularBytes = await regularFile.readAsBytes();
        final boldBytes = await boldFile.readAsBytes();
        _cachedRegularFont = pw.Font.ttf(regularBytes.buffer.asByteData());
        _cachedBoldFont = pw.Font.ttf(boldBytes.buffer.asByteData());
      }
    } catch (_) {}
  }

  static Future<pw.ThemeData> _buildTheme() async {
    if (_cachedRegularFont == null || _cachedBoldFont == null) {
      await loadFonts();
    }
    final fontRegular = _cachedRegularFont ?? pw.Font.helvetica();
    final fontBold = _cachedBoldFont ?? pw.Font.helveticaBold();

    return pw.ThemeData.withFont(
      base: fontRegular,
      bold: fontBold,
      fontFallback: [
        if (_cachedRegularFont != null && fontRegular != _cachedRegularFont)
          _cachedRegularFont!,
      ],
    );
  }

  // ===========================================================================
  // 1. Outstanding Produce PDF (Unreconciled Entries Only)
  // ===========================================================================
  static Future<Uint8List> generateOutstandingProducePdf({
    required Household household,
    ProduceMerchant? merchant,
    required List<ProduceDeliveryItem> items,
    required Map<String, ProduceDelivery> deliveryMap,
    required Map<String, ProduceMerchant> merchantMap,
  }) async {
    final pdf = pw.Document(
      title: 'Outstanding Produce Report',
      author: household.name,
      creator: 'Digital Khetala Hisab-Kitab',
    );
    final theme = await _buildTheme();
    final nowBs = DateTime.now().toNepaliDateTime();
    final dateStr = NepaliDateFormat('yyyy MMMM d').format(nowBs);

    // Group items by product and unit for summary
    final Map<String, Map<String, double>> aggregations = {};
    for (final item in items) {
      final qty = double.tryParse(item.quantity) ?? 0.0;
      aggregations.putIfAbsent(item.productName, () => {});
      aggregations[item.productName]![item.unit] =
          (aggregations[item.productName]![item.unit] ?? 0.0) + qty;
    }

    pdf.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          // Header
          pw.Center(
            child: pw.Text(
              household.name,
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Center(
            child: pw.Text(
              'Outstanding Produce Report (बाँकी उपज विवरण)',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
          ),
          if (merchant != null)
            pw.Center(
              child: pw.Text(
                'Merchant: ${merchant.name}',
                style: const pw.TextStyle(fontSize: 12),
              ),
            ),
          pw.Center(
            child: pw.Text(
              'Date: $dateStr (वि.सं.)',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
            ),
          ),
          pw.Divider(thickness: 1.5),
          pw.SizedBox(height: 10),

          // Total Unit Summary Box
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Quantity Summary (Separate Units):',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11),
                ),
                pw.SizedBox(height: 4),
                ...aggregations.entries.map((entry) {
                  final unitSummaries = entry.value.entries
                      .map((u) =>
                          '${u.value.toStringAsFixed(u.value.truncateToDouble() == u.value ? 0 : 2)} ${u.key}')
                      .join(', ');
                  return pw.Text(
                    '• ${entry.key}: $unitSummaries',
                    style: const pw.TextStyle(fontSize: 10),
                  );
                }),
              ],
            ),
          ),
          pw.SizedBox(height: 14),

          // Itemized Table
          pw.TableHelper.fromTextArray(
            headers: ['SN', 'Date (BS)', 'Merchant', 'Product', 'Quantity', 'Unit', 'Notes'],
            data: List.generate(items.length, (index) {
              final item = items[index];
              final del = deliveryMap[item.deliveryId];
              final merch = merchantMap[del?.merchantId ?? ''];
              final bs = del?.deliveryDate.toNepaliDateTime();
              final dateLabel =
                  bs != null ? NepaliDateFormat('yyyy-MM-dd').format(bs) : '-';

              return [
                '${index + 1}',
                dateLabel,
                merch?.name ?? '-',
                item.productName,
                item.quantity,
                item.unit,
                item.notes ?? '',
              ];
            }),
            headerStyle:
                pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
            cellStyle: const pw.TextStyle(fontSize: 9),
            headerDecoration:
                const pw.BoxDecoration(color: PdfColors.grey200),
            cellAlignment: pw.Alignment.centerLeft,
            cellPadding:
                const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  // ===========================================================================
  // 2. Outstanding Payment PDF (Reconciled but Unpaid/Partial Settlements)
  // ===========================================================================
  static Future<Uint8List> generateOutstandingPaymentPdf({
    required Household household,
    ProduceMerchant? merchant,
    required List<ProduceSettlement> settlements,
    required Map<String, int> receivedPaisaMap,
    required Map<String, ProduceMerchant> merchantMap,
  }) async {
    final pdf = pw.Document(
      title: 'Outstanding Payment Report',
      author: household.name,
      creator: 'Digital Khetala Hisab-Kitab',
    );
    final theme = await _buildTheme();
    final nowBs = DateTime.now().toNepaliDateTime();
    final dateStr = NepaliDateFormat('yyyy MMMM d').format(nowBs);

    int totalAgreedPaisa = 0;
    int totalReceivedPaisa = 0;
    int totalRemainingPaisa = 0;

    for (final s in settlements) {
      final rec = receivedPaisaMap[s.id] ?? 0;
      final rem = s.agreedAmountPaisa - rec;
      totalAgreedPaisa += s.agreedAmountPaisa;
      totalReceivedPaisa += rec;
      if (rem > 0) totalRemainingPaisa += rem;
    }

    pdf.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          pw.Center(
            child: pw.Text(
              household.name,
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Center(
            child: pw.Text(
              'Outstanding Payment Report (बाँकी भुक्तानी विवरण)',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
          ),
          if (merchant != null)
            pw.Center(
              child: pw.Text(
                'Merchant: ${merchant.name}',
                style: const pw.TextStyle(fontSize: 12),
              ),
            ),
          pw.Center(
            child: pw.Text(
              'Date: $dateStr (वि.सं.)',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
            ),
          ),
          pw.Divider(thickness: 1.5),
          pw.SizedBox(height: 10),

          // Financial Summary
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                pw.Column(
                  children: [
                    pw.Text('Total Agreed', style: const pw.TextStyle(fontSize: 10)),
                    pw.Text(
                      Money.fromPaisa(totalAgreedPaisa).formatAdaptive(),
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Text('Total Received', style: const pw.TextStyle(fontSize: 10)),
                    pw.Text(
                      Money.fromPaisa(totalReceivedPaisa).formatAdaptive(),
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 13,
                        color: PdfColors.green800,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Text('Total Outstanding', style: const pw.TextStyle(fontSize: 10)),
                    pw.Text(
                      Money.fromPaisa(totalRemainingPaisa).formatAdaptive(),
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 13,
                        color: PdfColors.red800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),

          // Table
          pw.TableHelper.fromTextArray(
            headers: [
              'SN',
              'Date (BS)',
              'Merchant',
              'Period',
              'Agreed (रू)',
              'Received (रू)',
              'Remaining (रू)',
              'Status',
            ],
            data: List.generate(settlements.length, (index) {
              final s = settlements[index];
              final merch = merchantMap[s.merchantId];
              final bs = s.settlementDate.toNepaliDateTime();
              final dateLabel = NepaliDateFormat('yyyy-MM-dd').format(bs);
              final rec = receivedPaisaMap[s.id] ?? 0;
              final rem = s.agreedAmountPaisa - rec;

              return [
                '${index + 1}',
                dateLabel,
                merch?.name ?? '-',
                s.reconciledPeriodLabel,
                Money.fromPaisa(s.agreedAmountPaisa).formatAdaptive(),
                Money.fromPaisa(rec).formatAdaptive(),
                Money.fromPaisa(rem > 0 ? rem : 0).formatAdaptive(),
                s.paymentStatus.name.toUpperCase(),
              ];
            }),
            headerStyle:
                pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
            cellStyle: const pw.TextStyle(fontSize: 9),
            headerDecoration:
                const pw.BoxDecoration(color: PdfColors.grey200),
            cellAlignment: pw.Alignment.centerLeft,
            cellPadding:
                const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  // ===========================================================================
  // 3. Settlement Receipt PDF (Quantities, Agreed Amount & Payments)
  // ===========================================================================
  static Future<Uint8List> generateSettlementReceiptPdf({
    required Household household,
    required ProduceMerchant merchant,
    required ProduceSettlement settlement,
    required List<ProduceDeliveryItem> items,
    required List<ProducePaymentInstallment> installments,
  }) async {
    final pdf = pw.Document(
      title: 'Settlement Receipt - ${settlement.reconciledPeriodLabel}',
      author: household.name,
      creator: 'Digital Khetala Hisab-Kitab',
    );
    final theme = await _buildTheme();
    final bs = settlement.settlementDate.toNepaliDateTime();
    final dateStr = NepaliDateFormat('yyyy MMMM d').format(bs);

    final totalReceivedPaisa =
        installments.fold<int>(0, (sum, i) => sum + i.amountPaisa);
    final remainingPaisa = settlement.agreedAmountPaisa - totalReceivedPaisa;

    // Unit totals
    final Map<String, Map<String, double>> aggregations = {};
    for (final item in items) {
      final qty = double.tryParse(item.quantity) ?? 0.0;
      aggregations.putIfAbsent(item.productName, () => {});
      aggregations[item.productName]![item.unit] =
          (aggregations[item.productName]![item.unit] ?? 0.0) + qty;
    }

    pdf.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          // Header
          pw.Center(
            child: pw.Text(
              household.name,
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Center(
            child: pw.Text(
              'Produce Settlement Receipt (हिसाब फर्छ्यौट रसिद)',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.Center(
            child: pw.Text(
              'Period: ${settlement.reconciledPeriodLabel}',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.Center(
            child: pw.Text(
              'Date: $dateStr (वि.सं.)',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
            ),
          ),
          pw.Divider(thickness: 1.5),
          pw.SizedBox(height: 10),

          // Merchant and Financial Details
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('Buyer / Merchant: ${merchant.name}',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                  if (merchant.notes != null)
                    pw.Text('Notes: ${merchant.notes}',
                        style: const pw.TextStyle(fontSize: 10)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('Status: ${settlement.paymentStatus.name.toUpperCase()}',
                      style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          color: settlement.paymentStatus ==
                                  ProducePaymentStatus.paid
                              ? PdfColors.green800
                              : PdfColors.orange800)),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 12),

          // Reconciled Products Section
          pw.Text('Reconciled Produce Quantities:',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
          pw.SizedBox(height: 4),
          pw.TableHelper.fromTextArray(
            headers: ['SN', 'Product', 'Quantity', 'Unit', 'Notes'],
            data: List.generate(items.length, (index) {
              final item = items[index];
              return [
                '${index + 1}',
                item.productName,
                item.quantity,
                item.unit,
                item.notes ?? '',
              ];
            }),
            headerStyle:
                pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
            cellStyle: const pw.TextStyle(fontSize: 9),
            headerDecoration:
                const pw.BoxDecoration(color: PdfColors.grey200),
            cellAlignment: pw.Alignment.centerLeft,
            cellPadding:
                const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          ),
          pw.SizedBox(height: 12),

          // Payment Installments Section
          pw.Text('Payment Installments History:',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
          pw.SizedBox(height: 4),
          if (installments.isEmpty)
            pw.Text('No payment received yet.',
                style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700))
          else
            pw.TableHelper.fromTextArray(
              headers: ['SN', 'Payment Date (BS)', 'Amount (रू)', 'Notes'],
              data: List.generate(installments.length, (index) {
                final inst = installments[index];
                final instBs = inst.paymentDate.toNepaliDateTime();
                final dateLabel =
                    NepaliDateFormat('yyyy-MM-dd').format(instBs);
                return [
                  '${index + 1}',
                  dateLabel,
                  Money.fromPaisa(inst.amountPaisa).formatAdaptive(),
                  inst.notes ?? '',
                ];
              }),
              headerStyle:
                  pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headerDecoration:
                  const pw.BoxDecoration(color: PdfColors.grey200),
              cellAlignment: pw.Alignment.centerLeft,
              cellPadding:
                  const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            ),
          pw.SizedBox(height: 14),

          // Bottom Balances Box
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                pw.Text(
                  'Agreed Total: ${Money.fromPaisa(settlement.agreedAmountPaisa).formatAdaptive()}',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11),
                ),
                pw.Text(
                  'Received: ${Money.fromPaisa(totalReceivedPaisa).formatAdaptive()}',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 11,
                    color: PdfColors.green800,
                  ),
                ),
                pw.Text(
                  'Remaining: ${Money.fromPaisa(remainingPaisa > 0 ? remainingPaisa : 0).formatAdaptive()}',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 11,
                    color: remainingPaisa > 0 ? PdfColors.red800 : PdfColors.grey700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  // ===========================================================================
  // 4. All-Time Produce Report PDF
  // ===========================================================================
  static Future<Uint8List> generateAllTimeReportPdf({
    required Household household,
    ProduceMerchant? merchant,
    required List<ProduceDelivery> deliveries,
    required List<ProduceDeliveryItem> items,
    required List<ProduceSettlement> settlements,
    required Map<String, int> receivedPaisaMap,
    required Map<String, ProduceMerchant> merchantMap,
  }) async {
    final pdf = pw.Document(
      title: 'All-Time Produce Report',
      author: household.name,
      creator: 'Digital Khetala Hisab-Kitab',
    );
    final theme = await _buildTheme();
    final nowBs = DateTime.now().toNepaliDateTime();
    final dateStr = NepaliDateFormat('yyyy MMMM d').format(nowBs);

    int totalAgreed = 0;
    int totalReceived = 0;
    for (final s in settlements) {
      totalAgreed += s.agreedAmountPaisa;
      totalReceived += receivedPaisaMap[s.id] ?? 0;
    }

    pdf.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          pw.Center(
            child: pw.Text(
              household.name,
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Center(
            child: pw.Text(
              'All-Time Produce Report (सम्पूर्ण उपज विवरण)',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
          ),
          if (merchant != null)
            pw.Center(
              child: pw.Text(
                'Merchant: ${merchant.name}',
                style: const pw.TextStyle(fontSize: 12),
              ),
            ),
          pw.Center(
            child: pw.Text(
              'Generated: $dateStr (वि.सं.)',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
            ),
          ),
          pw.Divider(thickness: 1.5),
          pw.SizedBox(height: 8),

          pw.Text(
            'Deliveries: ${deliveries.length} | Items: ${items.length} | Settlements: ${settlements.length}',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11),
          ),
          pw.Text(
            'Total Reconciled Amount: ${Money.fromPaisa(totalAgreed).formatAdaptive()} | Received: ${Money.fromPaisa(totalReceived).formatAdaptive()}',
            style: const pw.TextStyle(fontSize: 11),
          ),
          pw.SizedBox(height: 12),

          // Deliveries & Items List
          pw.Text('Delivered Items Summary:',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
          pw.SizedBox(height: 4),
          pw.TableHelper.fromTextArray(
            headers: ['SN', 'Product', 'Quantity', 'Unit', 'Status'],
            data: List.generate(items.length, (index) {
              final item = items[index];
              return [
                '${index + 1}',
                item.productName,
                item.quantity,
                item.unit,
                item.isSettled ? 'SETTLED' : 'UNSETTLED',
              ];
            }),
            headerStyle:
                pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
            cellStyle: const pw.TextStyle(fontSize: 9),
            headerDecoration:
                const pw.BoxDecoration(color: PdfColors.grey200),
            cellAlignment: pw.Alignment.centerLeft,
            cellPadding:
                const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  // ===========================================================================
  // 5. Yearly Income Summary PDF (Actual Money Received)
  // ===========================================================================
  static Future<Uint8List> generateYearlyIncomeSummaryPdf({
    required Household household,
    ProduceMerchant? merchant,
    required List<ProducePaymentInstallment> installments,
    required Map<String, ProduceSettlement> settlementMap,
    required Map<String, ProduceMerchant> merchantMap,
  }) async {
    final pdf = pw.Document(
      title: 'Yearly Produce Income Summary',
      author: household.name,
      creator: 'Digital Khetala Hisab-Kitab',
    );
    final theme = await _buildTheme();
    final nowBs = DateTime.now().toNepaliDateTime();
    final dateStr = NepaliDateFormat('yyyy MMMM d').format(nowBs);

    // Group installments by BS Year
    final Map<int, List<ProducePaymentInstallment>> yearMap = {};
    for (final inst in installments) {
      final bs = inst.paymentDate.toNepaliDateTime();
      yearMap.putIfAbsent(bs.year, () => []).add(inst);
    }

    final sortedYears = yearMap.keys.toList()..sort((a, b) => b.compareTo(a));
    final grandTotalPaisa =
        installments.fold<int>(0, (sum, i) => sum + i.amountPaisa);

    pdf.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          pw.Center(
            child: pw.Text(
              household.name,
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Center(
            child: pw.Text(
              'Yearly Income Summary - Actual Money Received (वार्षिक आम्दानी सारांश)',
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
          ),
          if (merchant != null)
            pw.Center(
              child: pw.Text(
                'Merchant: ${merchant.name}',
                style: const pw.TextStyle(fontSize: 12),
              ),
            ),
          pw.Center(
            child: pw.Text(
              'Date: $dateStr (वि.सं.)',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
            ),
          ),
          pw.Divider(thickness: 1.5),
          pw.SizedBox(height: 8),

          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Total Actual Money Received Across All Years:',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
              pw.Text(
                Money.fromPaisa(grandTotalPaisa).formatAdaptive(),
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 13,
                  color: PdfColors.green800,
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 12),

          ...sortedYears.map((year) {
            final yearInsts = yearMap[year]!;
            final yearTotalPaisa =
                yearInsts.fold<int>(0, (sum, i) => sum + i.amountPaisa);

            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  color: PdfColors.grey300,
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'BS Year: $year (वि.सं. $year)',
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                      pw.Text(
                        'Total: ${Money.fromPaisa(yearTotalPaisa).formatAdaptive()}',
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 11,
                          color: PdfColors.green900,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.TableHelper.fromTextArray(
                  headers: ['SN', 'Date (BS)', 'Merchant', 'Period', 'Amount (रू)', 'Notes'],
                  data: List.generate(yearInsts.length, (index) {
                    final inst = yearInsts[index];
                    final s = settlementMap[inst.settlementId];
                    final merch = merchantMap[s?.merchantId ?? ''];
                    final instBs = inst.paymentDate.toNepaliDateTime();
                    final dateLabel =
                        NepaliDateFormat('yyyy-MM-dd').format(instBs);

                    return [
                      '${index + 1}',
                      dateLabel,
                      merch?.name ?? '-',
                      s?.reconciledPeriodLabel ?? '-',
                      Money.fromPaisa(inst.amountPaisa).formatAdaptive(),
                      inst.notes ?? '',
                    ];
                  }),
                  headerStyle:
                      pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
                  cellStyle: const pw.TextStyle(fontSize: 8.5),
                  headerDecoration:
                      const pw.BoxDecoration(color: PdfColors.grey100),
                  cellAlignment: pw.Alignment.centerLeft,
                  cellPadding: const pw.EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 3,
                  ),
                ),
                pw.SizedBox(height: 12),
              ],
            );
          }),
        ],
      ),
    );

    return pdf.save();
  }
}
