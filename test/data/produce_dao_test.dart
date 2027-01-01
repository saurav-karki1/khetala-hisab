import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/produce_dao.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery_item.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_merchant.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_payment_installment.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_payment_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_settlement.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late HouseholdDao householdDao;
  late ProduceDao produceDao;

  setUp(() async {
    db = AppDatabase.inMemory();
    householdDao = HouseholdDao(db);
    produceDao = ProduceDao(db);

    // Setup base households for testing isolation
    await householdDao.createHousehold(
      Household(
        id: 'hh-1',
        name: 'Household 1',
        createdAt: DateTime.now().toUtc(),
      ),
    );
    await householdDao.createHousehold(
      Household(
        id: 'hh-2',
        name: 'Household 2',
        createdAt: DateTime.now().toUtc(),
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('ProduceDao - Merchants', () {
    test('Can insert, retrieve and archive merchants', () async {
      final now = DateTime.now().toUtc();
      final merchant = ProduceMerchant(
        id: 'm-1',
        householdId: 'hh-1',
        name: 'Balkhu Traders',
        notes: 'Main wholesale',
        createdAt: now,
        clientId: 'c-m-1',
      );

      await produceDao.insertMerchant(merchant);
      final retrieved = await produceDao.getMerchantById('m-1');
      expect(retrieved, isNotNull);
      expect(retrieved!.name, equals('Balkhu Traders'));
      expect(retrieved.isActive, isTrue);

      // Archive
      await produceDao.archiveMerchant('m-1');
      final afterArchive = await produceDao.getMerchantById('m-1');
      expect(afterArchive!.isActive, isFalse);

      final activeMerchants =
          await produceDao.getMerchantsForHousehold('hh-1', activeOnly: true);
      expect(activeMerchants, isEmpty);

      final allMerchants =
          await produceDao.getMerchantsForHousehold('hh-1', activeOnly: false);
      expect(allMerchants.length, equals(1));
    });

    test('Household isolation: merchants are separated by householdId', () async {
      final now = DateTime.now().toUtc();
      await produceDao.insertMerchant(
        ProduceMerchant(
          id: 'm-hh1',
          householdId: 'hh-1',
          name: 'Merchant HH1',
          createdAt: now,
          clientId: 'c-1',
        ),
      );
      await produceDao.insertMerchant(
        ProduceMerchant(
          id: 'm-hh2',
          householdId: 'hh-2',
          name: 'Merchant HH2',
          createdAt: now,
          clientId: 'c-2',
        ),
      );

      final list1 = await produceDao.getMerchantsForHousehold('hh-1');
      expect(list1.length, equals(1));
      expect(list1.first.name, equals('Merchant HH1'));

      final list2 = await produceDao.getMerchantsForHousehold('hh-2');
      expect(list2.length, equals(1));
      expect(list2.first.name, equals('Merchant HH2'));
    });
  });

  group('ProduceDao - Deliveries & Items', () {
    test('Can insert deliveries with multiple product items', () async {
      final now = DateTime.now().toUtc();
      await produceDao.insertMerchant(
        ProduceMerchant(
          id: 'm-1',
          householdId: 'hh-1',
          name: 'Kathmandu Fresh',
          createdAt: now,
          clientId: 'c-m-1',
        ),
      );

      await produceDao.insertDelivery(
        ProduceDelivery(
          id: 'd-1',
          householdId: 'hh-1',
          merchantId: 'm-1',
          deliveryDate: now,
          notes: 'Morning shipment',
          createdAt: now,
          clientId: 'c-d-1',
        ),
      );

      await produceDao.insertDeliveryItem(
        ProduceDeliveryItem(
          id: 'item-1',
          householdId: 'hh-1',
          deliveryId: 'd-1',
          productName: 'Cauliflower',
          quantity: '100',
          unit: 'KG',
          createdAt: now,
          clientId: 'c-i-1',
        ),
      );
      await produceDao.insertDeliveryItem(
        ProduceDeliveryItem(
          id: 'item-2',
          householdId: 'hh-1',
          deliveryId: 'd-1',
          productName: 'Green Peas',
          quantity: '40.5',
          unit: 'KG',
          createdAt: now,
          clientId: 'c-i-2',
        ),
      );

      final items = await produceDao.getItemsForDelivery('d-1');
      expect(items.length, equals(2));
      expect(items.any((i) => i.productName == 'Cauliflower'), isTrue);
      expect(items.any((i) => i.productName == 'Green Peas'), isTrue);

      final unsettled = await produceDao.getUnsettledItemsForMerchant('m-1');
      expect(unsettled.length, equals(2));
    });
  });

  group('ProduceDao - Settlements & Installments', () {
    test('Settlement reconciles selected items and handles partial/full payments', () async {
      final now = DateTime.now().toUtc();
      await produceDao.insertMerchant(
        ProduceMerchant(
          id: 'm-1',
          householdId: 'hh-1',
          name: 'Merchant Test',
          createdAt: now,
          clientId: 'c-m-1',
        ),
      );

      await produceDao.insertDelivery(
        ProduceDelivery(
          id: 'd-1',
          householdId: 'hh-1',
          merchantId: 'm-1',
          deliveryDate: now,
          createdAt: now,
          clientId: 'c-d-1',
        ),
      );

      await produceDao.insertDeliveryItem(
        ProduceDeliveryItem(
          id: 'i-1',
          householdId: 'hh-1',
          deliveryId: 'd-1',
          productName: 'Apples',
          quantity: '10',
          unit: 'Bora',
          createdAt: now,
          clientId: 'c-i-1',
        ),
      );
      await produceDao.insertDeliveryItem(
        ProduceDeliveryItem(
          id: 'i-2',
          householdId: 'hh-1',
          deliveryId: 'd-1',
          productName: 'Oranges',
          quantity: '5',
          unit: 'Bora',
          createdAt: now,
          clientId: 'c-i-2',
        ),
      );

      // Create settlement for NPR 10,000 (1,000,000 paisa) with NPR 4,000 initial payment
      final settlement = ProduceSettlement(
        id: 's-1',
        householdId: 'hh-1',
        merchantId: 'm-1',
        settlementDate: now,
        reconciledPeriodLabel: 'Mangsir 2081',
        agreedAmountPaisa: 1000000,
        paymentStatus: ProducePaymentStatus.partial,
        createdAt: now,
        clientId: 'c-s-1',
      );

      final initialPayment = ProducePaymentInstallment(
        id: 'p-1',
        householdId: 'hh-1',
        settlementId: 's-1',
        paymentDate: now,
        amountPaisa: 400000,
        notes: 'Initial cash received',
        createdAt: now,
        clientId: 'c-p-1',
      );

      await produceDao.createSettlementWithItems(
        settlement: settlement,
        deliveryItemIds: ['i-1', 'i-2'],
        initialPayment: initialPayment,
      );

      // Check items are settled
      final unsettled = await produceDao.getUnsettledItemsForMerchant('m-1');
      expect(unsettled, isEmpty);

      final settledItems = await produceDao.getItemsForSettlement('s-1');
      expect(settledItems.length, equals(2));

      // Check payment & remaining balance
      final received1 =
          await produceDao.getTotalReceivedPaisaForSettlement('s-1');
      expect(received1, equals(400000));

      final remaining1 =
          await produceDao.getRemainingBalancePaisaForSettlement('s-1');
      expect(remaining1, equals(600000)); // NPR 6,000 remaining

      // Check settlement is outstanding
      final outstanding =
          await produceDao.getOutstandingPaymentsForHousehold('hh-1');
      expect(outstanding.length, equals(1));

      // Make second installment for remaining NPR 6,000
      final secondPayment = ProducePaymentInstallment(
        id: 'p-2',
        householdId: 'hh-1',
        settlementId: 's-1',
        paymentDate: now,
        amountPaisa: 600000,
        notes: 'Final bank transfer',
        createdAt: now,
        clientId: 'c-p-2',
      );
      await produceDao.insertPaymentInstallment(secondPayment);

      final received2 =
          await produceDao.getTotalReceivedPaisaForSettlement('s-1');
      expect(received2, equals(1000000));

      final remaining2 =
          await produceDao.getRemainingBalancePaisaForSettlement('s-1');
      expect(remaining2, equals(0));

      final updatedSettlement = await produceDao.getSettlementById('s-1');
      expect(updatedSettlement!.paymentStatus, equals(ProducePaymentStatus.paid));

      // Should no longer be outstanding
      final outstandingAfter =
          await produceDao.getOutstandingPaymentsForHousehold('hh-1');
      expect(outstandingAfter, isEmpty);
    });
  });
}
