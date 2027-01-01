import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery_item.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_merchant.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_payment_installment.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_payment_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_settlement.dart';
import 'package:digital_khetala_hisab_kitab/features/reports/services/produce_pdf_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final household = Household(
    id: 'hh-1',
    name: 'Shrestha Farm',
    createdAt: DateTime(2024, 1, 1).toUtc(),
    updatedAt: DateTime(2024, 1, 1).toUtc(),
  );

  final merchant = ProduceMerchant(
    id: 'm-1',
    householdId: 'hh-1',
    name: 'Kalimati Tarkari Wholesale',
    notes: 'Regular wholesale buyer',
    createdAt: DateTime(2024, 1, 1).toUtc(),
    clientId: 'c-m-1',
  );

  final delivery = ProduceDelivery(
    id: 'd-1',
    householdId: 'hh-1',
    merchantId: 'm-1',
    deliveryDate: DateTime(2024, 9, 15).toUtc(),
    notes: 'Morning harvest',
    createdAt: DateTime(2024, 9, 15).toUtc(),
    clientId: 'c-d-1',
  );

  final item1 = ProduceDeliveryItem(
    id: 'di-1',
    householdId: 'hh-1',
    deliveryId: 'd-1',
    productName: 'Golbheda (Tomato)',
    quantity: '25.5',
    unit: 'KG',
    createdAt: DateTime(2024, 9, 15).toUtc(),
    clientId: 'c-di-1',
  );

  final item2 = ProduceDeliveryItem(
    id: 'di-2',
    householdId: 'hh-1',
    deliveryId: 'd-1',
    productName: 'Banda Kobi (Cabbage)',
    quantity: '3',
    unit: 'Bora',
    createdAt: DateTime(2024, 9, 15).toUtc(),
    clientId: 'c-di-2',
  );

  final settlement = ProduceSettlement(
    id: 's-1',
    householdId: 'hh-1',
    merchantId: 'm-1',
    settlementDate: DateTime(2024, 9, 20).toUtc(),
    reconciledPeriodLabel: 'Ashwin 2081',
    agreedAmountPaisa: 1500000, // NPR 15,000.00
    paymentStatus: ProducePaymentStatus.partial,
    notes: 'Negotiated wholesale rate',
    createdAt: DateTime(2024, 9, 20).toUtc(),
    clientId: 'c-s-1',
  );

  final installment1 = ProducePaymentInstallment(
    id: 'pi-1',
    householdId: 'hh-1',
    settlementId: 's-1',
    paymentDate: DateTime(2024, 9, 20).toUtc(),
    amountPaisa: 1000000, // NPR 10,000.00
    notes: 'Advance transfer',
    createdAt: DateTime(2024, 9, 20).toUtc(),
    clientId: 'c-pi-1',
  );

  group('ProducePdfService - 5 Report Types Generation', () {
    test('1. Outstanding Produce PDF generates valid bytes', () async {
      final bytes = await ProducePdfService.generateOutstandingProducePdf(
        household: household,
        merchant: merchant,
        items: [item1, item2],
        deliveryMap: {'d-1': delivery},
        merchantMap: {'m-1': merchant},
      );

      expect(bytes, isNotEmpty);
      expect(bytes.length, greaterThan(1000));
      // PDF header magic bytes "%PDF-"
      expect(String.fromCharCodes(bytes.sublist(0, 5)), equals('%PDF-'));
    });

    test('2. Outstanding Payment PDF generates valid bytes', () async {
      final bytes = await ProducePdfService.generateOutstandingPaymentPdf(
        household: household,
        merchant: merchant,
        settlements: [settlement],
        receivedPaisaMap: {'s-1': 1000000},
        merchantMap: {'m-1': merchant},
      );

      expect(bytes, isNotEmpty);
      expect(bytes.length, greaterThan(1000));
      expect(String.fromCharCodes(bytes.sublist(0, 5)), equals('%PDF-'));
    });

    test('3. Settlement Receipt PDF generates valid bytes', () async {
      final bytes = await ProducePdfService.generateSettlementReceiptPdf(
        household: household,
        merchant: merchant,
        settlement: settlement,
        items: [item1, item2],
        installments: [installment1],
      );

      expect(bytes, isNotEmpty);
      expect(bytes.length, greaterThan(1000));
      expect(String.fromCharCodes(bytes.sublist(0, 5)), equals('%PDF-'));
    });

    test('4. All-Time Produce Report PDF generates valid bytes', () async {
      final bytes = await ProducePdfService.generateAllTimeReportPdf(
        household: household,
        merchant: merchant,
        deliveries: [delivery],
        items: [item1, item2],
        settlements: [settlement],
        receivedPaisaMap: {'s-1': 1000000},
        merchantMap: {'m-1': merchant},
      );

      expect(bytes, isNotEmpty);
      expect(bytes.length, greaterThan(1000));
      expect(String.fromCharCodes(bytes.sublist(0, 5)), equals('%PDF-'));
    });

    test('5. Yearly Income Summary PDF generates valid bytes', () async {
      final bytes = await ProducePdfService.generateYearlyIncomeSummaryPdf(
        household: household,
        merchant: merchant,
        installments: [installment1],
        settlementMap: {'s-1': settlement},
        merchantMap: {'m-1': merchant},
      );

      expect(bytes, isNotEmpty);
      expect(bytes.length, greaterThan(1000));
      expect(String.fromCharCodes(bytes.sublist(0, 5)), equals('%PDF-'));
    });
  });
}
