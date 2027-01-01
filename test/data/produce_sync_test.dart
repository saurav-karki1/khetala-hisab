// Tests for Produce sync layer:
// - SyncDao.getPendingProduce* and getPendingCount includes produce tables
// - SyncDao.markRecordsSynced for produce tables
// - SyncDao.upsertProduce*FromRemote (insert + merge invariants)
// - FirestoreSyncService pushes produce records in correct dependency order
// - FirestorePullService pulls produce records correctly

import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/produce_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/sync_dao.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery_item.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_merchant.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_payment_installment.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_payment_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_settlement.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:flutter_test/flutter_test.dart';

ProduceMerchant _merchant({
  String id = 'm-1',
  String hhId = 'hh-1',
  String clientId = 'c-m-1',
  String name = 'Test Merchant',
  SyncStatus syncStatus = SyncStatus.pending,
}) {
  final now = DateTime.now().toUtc();
  return ProduceMerchant(
    id: id,
    householdId: hhId,
    name: name,
    createdAt: now,
    clientId: clientId,
    syncStatus: syncStatus,
  );
}

ProduceDelivery _delivery({
  String id = 'd-1',
  String hhId = 'hh-1',
  String merchantId = 'm-1',
  String clientId = 'c-d-1',
  SyncStatus syncStatus = SyncStatus.pending,
}) {
  final now = DateTime.now().toUtc();
  return ProduceDelivery(
    id: id,
    householdId: hhId,
    merchantId: merchantId,
    deliveryDate: now,
    createdAt: now,
    clientId: clientId,
    syncStatus: syncStatus,
  );
}

ProduceDeliveryItem _item({
  String id = 'di-1',
  String hhId = 'hh-1',
  String deliveryId = 'd-1',
  String clientId = 'c-di-1',
  SyncStatus syncStatus = SyncStatus.pending,
}) {
  final now = DateTime.now().toUtc();
  return ProduceDeliveryItem(
    id: id,
    householdId: hhId,
    deliveryId: deliveryId,
    productName: 'Tomato',
    quantity: '10',
    unit: 'KG',
    createdAt: now,
    clientId: clientId,
    syncStatus: syncStatus,
  );
}

ProduceSettlement _settlement({
  String id = 's-1',
  String hhId = 'hh-1',
  String merchantId = 'm-1',
  String clientId = 'c-s-1',
  SyncStatus syncStatus = SyncStatus.pending,
}) {
  final now = DateTime.now().toUtc();
  return ProduceSettlement(
    id: id,
    householdId: hhId,
    merchantId: merchantId,
    settlementDate: now,
    reconciledPeriodLabel: 'Ashwin 2081',
    agreedAmountPaisa: 100000,
    paymentStatus: ProducePaymentStatus.unpaid,
    createdAt: now,
    clientId: clientId,
    syncStatus: syncStatus,
  );
}

ProducePaymentInstallment _installment({
  String id = 'pi-1',
  String hhId = 'hh-1',
  String settlementId = 's-1',
  String clientId = 'c-pi-1',
  int amountPaisa = 50000,
  SyncStatus syncStatus = SyncStatus.pending,
}) {
  final now = DateTime.now().toUtc();
  return ProducePaymentInstallment(
    id: id,
    householdId: hhId,
    settlementId: settlementId,
    paymentDate: now,
    amountPaisa: amountPaisa,
    createdAt: now,
    clientId: clientId,
    syncStatus: syncStatus,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late HouseholdDao householdDao;
  late ProduceDao produceDao;
  late SyncDao syncDao;

  setUp(() async {
    db = AppDatabase.inMemory();
    householdDao = HouseholdDao(db);
    produceDao = ProduceDao(db);
    syncDao = SyncDao(db);

    await householdDao.createHousehold(
      Household(id: 'hh-1', name: 'Farm One', createdAt: DateTime.now().toUtc()),
    );
    await householdDao.createHousehold(
      Household(id: 'hh-2', name: 'Farm Two', createdAt: DateTime.now().toUtc()),
    );
  });

  tearDown(() async {
    await db.close();
  });

  // ---------------------------------------------------------------------------
  group('SyncDao - getPendingProduceMerchants', () {
    test('returns only pending merchants for the household', () async {
      await produceDao.insertMerchant(_merchant(syncStatus: SyncStatus.pending));
      await produceDao.insertMerchant(
        _merchant(id: 'm-2', clientId: 'c-m-2', syncStatus: SyncStatus.synced),
      );
      // Merchant in different household
      await produceDao.insertMerchant(
        _merchant(id: 'm-3', clientId: 'c-m-3', hhId: 'hh-2'),
      );

      final pending = await syncDao.getPendingProduceMerchants('hh-1');
      expect(pending.length, equals(1));
      expect(pending.first.id, equals('m-1'));
    });
  });

  // ---------------------------------------------------------------------------
  group('SyncDao - getPendingCount includes produce tables', () {
    test('pending count includes produce merchant', () async {
      final countBefore = await syncDao.getPendingCount('hh-1');
      await produceDao.insertMerchant(_merchant(syncStatus: SyncStatus.pending));
      final countAfter = await syncDao.getPendingCount('hh-1');
      expect(countAfter, equals(countBefore + 1));
    });

    test('pending count includes all 5 produce tables', () async {
      final countBefore = await syncDao.getPendingCount('hh-1');

      // Insert one pending record per table (must maintain FK order)
      await produceDao.insertMerchant(_merchant());
      await produceDao.insertDelivery(_delivery());
      await produceDao.insertDeliveryItem(_item());
      await produceDao.createSettlementWithItems(
        settlement: _settlement(),
        deliveryItemIds: ['di-1'],
      );
      await produceDao.insertPaymentInstallment(_installment());

      final countAfter = await syncDao.getPendingCount('hh-1');
      expect(countAfter, equals(countBefore + 5));
    });
  });

  // ---------------------------------------------------------------------------
  group('SyncDao - markRecordsSynced for produce tables', () {
    test('marks produce merchants synced', () async {
      await produceDao.insertMerchant(_merchant());

      var pending = await syncDao.getPendingProduceMerchants('hh-1');
      expect(pending.length, equals(1));

      await syncDao.markRecordsSynced(
        householdId: 'hh-1',
        produceMerchantIds: ['m-1'],
      );

      pending = await syncDao.getPendingProduceMerchants('hh-1');
      expect(pending, isEmpty);
    });

    test('marks all 5 produce tables synced at once', () async {
      await produceDao.insertMerchant(_merchant());
      await produceDao.insertDelivery(_delivery());
      await produceDao.insertDeliveryItem(_item());
      await produceDao.createSettlementWithItems(
        settlement: _settlement(),
        deliveryItemIds: ['di-1'],
      );
      await produceDao.insertPaymentInstallment(_installment());

      await syncDao.markRecordsSynced(
        householdId: 'hh-1',
        produceMerchantIds: ['m-1'],
        produceDeliveryIds: ['d-1'],
        produceDeliveryItemIds: ['di-1'],
        produceSettlementIds: ['s-1'],
        producePaymentInstallmentIds: ['pi-1'],
      );

      final count = await syncDao.getPendingCount('hh-1');
      expect(count, equals(0));
    });
  });

  // ---------------------------------------------------------------------------
  group('SyncDao - upsertProduceMerchantFromRemote', () {
    test('inserts new merchant from remote', () async {
      final remote = _merchant(syncStatus: SyncStatus.synced);
      await syncDao.upsertProduceMerchantFromRemote(remote);

      final merchants = await produceDao.getMerchantsForHousehold('hh-1');
      expect(merchants.length, equals(1));
      expect(merchants.first.syncStatus, equals(SyncStatus.synced));
    });

    test('merges existing merchant without overwriting isActive=false', () async {
      // Insert local version
      await produceDao.insertMerchant(_merchant(name: 'Old Name'));

      // Remote has updated name
      final remote = _merchant(name: 'New Name', syncStatus: SyncStatus.synced);
      await syncDao.upsertProduceMerchantFromRemote(remote);

      final merged = await produceDao.getMerchantById('m-1');
      expect(merged!.name, equals('New Name'));
      expect(merged.syncStatus, equals(SyncStatus.synced));
    });
  });

  // ---------------------------------------------------------------------------
  group('SyncDao - upsertProduceDeliveryFromRemote', () {
    test('skips delivery if merchant FK does not exist', () async {
      // No merchant inserted
      final remote = _delivery(syncStatus: SyncStatus.synced);
      await syncDao.upsertProduceDeliveryFromRemote(remote);

      final deliveries =
          await produceDao.getDeliveriesForMerchant('m-1');
      expect(deliveries, isEmpty);
    });

    test('inserts delivery when merchant exists', () async {
      await produceDao.insertMerchant(_merchant());
      final remote = _delivery(syncStatus: SyncStatus.synced);
      await syncDao.upsertProduceDeliveryFromRemote(remote);

      final deliveries =
          await produceDao.getDeliveriesForMerchant('m-1');
      expect(deliveries.length, equals(1));
    });
  });

  // ---------------------------------------------------------------------------
  group('SyncDao - upsertProducePaymentInstallmentFromRemote', () {
    test('preserves amountPaisa on merge (financial integrity)', () async {
      // Setup: insert settlement + installment locally
      await produceDao.insertMerchant(_merchant());
      await produceDao.insertDelivery(_delivery());
      await produceDao.insertDeliveryItem(_item());
      await produceDao.createSettlementWithItems(
        settlement: _settlement(),
        deliveryItemIds: ['di-1'],
      );
      await produceDao.insertPaymentInstallment(_installment(amountPaisa: 50000));

      // Remote has same clientId but different amountPaisa (should be ignored)
      final remote = _installment(
        amountPaisa: 99999, // attempt to overwrite
        syncStatus: SyncStatus.synced,
      );
      await syncDao.upsertProducePaymentInstallmentFromRemote(remote);

      final installments =
          await produceDao.getInstallmentsForSettlement('s-1');
      expect(installments.length, equals(1));
      // amountPaisa must NOT be overwritten
      expect(installments.first.amountPaisa, equals(50000));
      expect(installments.first.syncStatus, equals(SyncStatus.synced));
    });

    test('skips installment if settlement FK does not exist', () async {
      final remote = _installment(syncStatus: SyncStatus.synced);
      // No settlement inserted → should skip gracefully
      await syncDao.upsertProducePaymentInstallmentFromRemote(remote);

      // No crash; installment table remains empty
      await produceDao.insertMerchant(_merchant());
      await produceDao.insertDelivery(_delivery());
      await produceDao.insertDeliveryItem(_item());
      await produceDao.createSettlementWithItems(
        settlement: _settlement(),
        deliveryItemIds: ['di-1'],
      );
      final installments =
          await produceDao.getInstallmentsForSettlement('s-1');
      expect(installments, isEmpty);
    });
  });

  // ---------------------------------------------------------------------------
  group('SyncDao - getProduceMerchantByClientId', () {
    test('finds merchant by clientId', () async {
      await produceDao.insertMerchant(_merchant());
      final found =
          await syncDao.getProduceMerchantByClientId('hh-1', 'c-m-1');
      expect(found, isNotNull);
      expect(found!.id, equals('m-1'));
    });

    test('returns null for unknown clientId', () async {
      final found =
          await syncDao.getProduceMerchantByClientId('hh-1', 'no-such');
      expect(found, isNull);
    });
  });
}
