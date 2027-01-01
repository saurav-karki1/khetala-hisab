import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery_item.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_merchant.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_payment_installment.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_payment_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_settlement.dart';
import 'package:digital_khetala_hisab_kitab/features/reports/services/produce_pdf_service.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/loading_error_views.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

enum _ReportType {
  outstandingProduce,
  outstandingPayment,
  settlementReceipt,
  allTime,
  yearlyIncome,
}

/// Screen allowing users to generate, preview, print, and share the 5 Produce Reports.
class ProduceReportsScreen extends ConsumerStatefulWidget {
  final String? initialMerchantId;

  const ProduceReportsScreen({super.key, this.initialMerchantId});

  @override
  ConsumerState<ProduceReportsScreen> createState() =>
      _ProduceReportsScreenState();
}

class _ProduceReportsScreenState extends ConsumerState<ProduceReportsScreen> {
  _ReportType _selectedReport = _ReportType.outstandingProduce;
  String? _selectedMerchantId;
  String? _selectedSettlementId;

  @override
  void initState() {
    super.initState();
    _selectedMerchantId = widget.initialMerchantId;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final householdId = ref.watch(activeHouseholdIdProvider);
    final householdAsync = ref.watch(activeHouseholdProvider);
    final merchantsAsync =
        ref.watch(produceMerchantsStreamProvider(householdId));

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.reports),
      ),
      body: householdAsync.when(
        loading: () => const LoadingView(),
        error: (err, _) => ErrorView(message: err.toString()),
        data: (household) {
          return Column(
            children: [
              // Top Control Bar: Merchant Filter & Report Type
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: theme.colorScheme.surfaceContainer,
                child: Column(
                  children: [
                    // Merchant Filter Dropdown
                    merchantsAsync.when(
                      data: (merchants) {
                        return DropdownButtonFormField<String?>(
                          initialValue: _selectedMerchantId,
                          decoration: InputDecoration(
                            labelText: l10n.merchants,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('All Merchants (सबै व्यापारीहरू)'),
                            ),
                            ...merchants.map(
                              (m) => DropdownMenuItem<String?>(
                                value: m.id,
                                child: Text(m.name),
                              ),
                            ),
                          ],
                          onChanged: (val) {
                            setState(() {
                              _selectedMerchantId = val;
                              _selectedSettlementId = null;
                            });
                          },
                        );
                      },
                      loading: () => const LinearProgressIndicator(),
                      error: (_, _) => const SizedBox.shrink(),
                    ),
                    const SizedBox(height: 8),

                    // Report Type Selector Chips
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ChoiceChip(
                            label: Text(l10n.outstandingProduceReport),
                            selected: _selectedReport ==
                                _ReportType.outstandingProduce,
                            onSelected: (_) => setState(() =>
                                _selectedReport =
                                    _ReportType.outstandingProduce),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: Text(l10n.outstandingPaymentReport),
                            selected: _selectedReport ==
                                _ReportType.outstandingPayment,
                            onSelected: (_) => setState(() =>
                                _selectedReport =
                                    _ReportType.outstandingPayment),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: Text(l10n.settlementReceipt),
                            selected: _selectedReport ==
                                _ReportType.settlementReceipt,
                            onSelected: (_) => setState(() =>
                                _selectedReport =
                                    _ReportType.settlementReceipt),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: Text(l10n.allTimeReport),
                            selected: _selectedReport == _ReportType.allTime,
                            onSelected: (_) => setState(
                                () => _selectedReport = _ReportType.allTime),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: Text(l10n.yearlyIncomeSummary),
                            selected:
                                _selectedReport == _ReportType.yearlyIncome,
                            onSelected: (_) => setState(() =>
                                _selectedReport = _ReportType.yearlyIncome),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // PDF Preview Area
              Expanded(
                child: _buildPdfPreview(context, household, l10n),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPdfPreview(
    BuildContext context,
    Household household,
    AppLocalizations l10n,
  ) {
    final dao = ref.watch(produceDaoProvider);

    return PdfPreview(
      build: (format) async {
        final merchants = await dao.getMerchantsForHousehold(household.id);
        final merchantMap = {for (final m in merchants) m.id: m};
        ProduceMerchant? selectedMerchant;
        if (_selectedMerchantId != null) {
          selectedMerchant = merchantMap[_selectedMerchantId];
        }

        switch (_selectedReport) {
          case _ReportType.outstandingProduce:
            List<ProduceDeliveryItem> items;
            if (_selectedMerchantId != null) {
              items = await dao.getUnsettledItemsForMerchant(_selectedMerchantId!);
            } else {
              items = await dao.getUnsettledItemsForHousehold(household.id);
            }

            // Load deliveries
            final deliveryMap = <String, ProduceDelivery>{};
            for (final item in items) {
              if (!deliveryMap.containsKey(item.deliveryId)) {
                final d = await dao.getDeliveryById(item.deliveryId);
                if (d != null) deliveryMap[item.deliveryId] = d;
              }
            }

            return ProducePdfService.generateOutstandingProducePdf(
              household: household,
              merchant: selectedMerchant,
              items: items,
              deliveryMap: deliveryMap,
              merchantMap: merchantMap,
            );

          case _ReportType.outstandingPayment:
            List<ProduceSettlement> settlements;
            if (_selectedMerchantId != null) {
              final all = await dao.getSettlementsForMerchant(_selectedMerchantId!);
              settlements = all.where((s) => s.paymentStatus != ProducePaymentStatus.paid).toList();
            } else {
              settlements = await dao.getOutstandingPaymentsForHousehold(household.id);
            }

            final receivedMap = <String, int>{};
            for (final s in settlements) {
              receivedMap[s.id] = await dao.getTotalReceivedPaisaForSettlement(s.id);
            }

            return ProducePdfService.generateOutstandingPaymentPdf(
              household: household,
              merchant: selectedMerchant,
              settlements: settlements,
              receivedPaisaMap: receivedMap,
              merchantMap: merchantMap,
            );

          case _ReportType.settlementReceipt:
            List<ProduceSettlement> settlements;
            if (_selectedMerchantId != null) {
              settlements = await dao.getSettlementsForMerchant(_selectedMerchantId!);
            } else {
              final all = await dao.getOutstandingPaymentsForHousehold(household.id);
              settlements = all;
            }

            if (settlements.isEmpty) {
              // Return blank document
              return ProducePdfService.generateOutstandingPaymentPdf(
                household: household,
                merchant: selectedMerchant,
                settlements: const [],
                receivedPaisaMap: const {},
                merchantMap: merchantMap,
              );
            }

            final settlement = (_selectedSettlementId != null
                ? settlements.firstWhere(
                    (s) => s.id == _selectedSettlementId,
                    orElse: () => settlements.first,
                  )
                : settlements.first);

            final items = await dao.getItemsForSettlement(settlement.id);
            final installments =
                await dao.getInstallmentsForSettlement(settlement.id);
            final merch =
                merchantMap[settlement.merchantId] ?? selectedMerchant ?? merchants.first;

            return ProducePdfService.generateSettlementReceiptPdf(
              household: household,
              merchant: merch,
              settlement: settlement,
              items: items,
              installments: installments,
            );

          case _ReportType.allTime:
            List<ProduceDelivery> deliveries = [];
            List<ProduceSettlement> settlements = [];
            if (_selectedMerchantId != null) {
              deliveries = await dao.getDeliveriesForMerchant(_selectedMerchantId!);
              settlements = await dao.getSettlementsForMerchant(_selectedMerchantId!);
            } else {
              for (final m in merchants) {
                deliveries.addAll(await dao.getDeliveriesForMerchant(m.id));
                settlements.addAll(await dao.getSettlementsForMerchant(m.id));
              }
            }

            final allItems = <ProduceDeliveryItem>[];
            for (final d in deliveries) {
              allItems.addAll(await dao.getItemsForDelivery(d.id));
            }

            final receivedMap = <String, int>{};
            for (final s in settlements) {
              receivedMap[s.id] = await dao.getTotalReceivedPaisaForSettlement(s.id);
            }

            return ProducePdfService.generateAllTimeReportPdf(
              household: household,
              merchant: selectedMerchant,
              deliveries: deliveries,
              items: allItems,
              settlements: settlements,
              receivedPaisaMap: receivedMap,
              merchantMap: merchantMap,
            );

          case _ReportType.yearlyIncome:
            List<ProduceSettlement> settlements = [];
            if (_selectedMerchantId != null) {
              settlements = await dao.getSettlementsForMerchant(_selectedMerchantId!);
            } else {
              for (final m in merchants) {
                settlements.addAll(await dao.getSettlementsForMerchant(m.id));
              }
            }

            final settlementMap = {for (final s in settlements) s.id: s};
            final allInstallments = <ProducePaymentInstallment>[];
            for (final s in settlements) {
              allInstallments.addAll(await dao.getInstallmentsForSettlement(s.id));
            }

            return ProducePdfService.generateYearlyIncomeSummaryPdf(
              household: household,
              merchant: selectedMerchant,
              installments: allInstallments,
              settlementMap: settlementMap,
              merchantMap: merchantMap,
            );
        }
      },
      canChangeOrientation: false,
      canChangePageFormat: false,
      allowPrinting: true,
      allowSharing: true,
      dpi: 110,
      maxPageWidth: 600,
      pdfFileName: 'Produce_Report_${_selectedReport.name}.pdf',
      loadingWidget: const Center(child: CircularProgressIndicator()),
      onError: (context, error) => Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text('Error generating PDF: $error'),
        ),
      ),
    );
  }
}
