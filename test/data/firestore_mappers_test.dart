import 'package:flutter_test/flutter_test.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/firestore_mappers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/attendance_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/auth_user.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/earnings_source.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household_user.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';

void main() {
  group('FirestoreMappers Serialization Tests', () {
    final testDate = DateTime.utc(2026, 10, 15, 12, 0, 0);

    test('WorkEntry round-trip preserves exact paisa and decimal quantity', () {
      final entry = WorkEntry(
        id: 'we-1',
        householdId: 'hh-1',
        workerId: 'w-1',
        workTypeId: 'wt-1',
        workDate: testDate,
        applicableRate: Money.fromPaisa(75000),
        workAmount: DecimalQuantity.parse('1.5'),
        earnings: Money.fromPaisa(112500),
        earningsSource: EarningsSource.calculated,
        attendanceType: AttendanceType.fullDay,
        notes: 'Planted maize',
        status: WorkEntryStatus.active,
        createdAt: testDate,
        updatedAt: testDate,
        createdBy: 'user-uid-1',
        syncStatus: SyncStatus.pending,
        clientId: 'client-we-1',
      );

      final map = FirestoreMappers.workEntryToFirestore(
        entry,
        includeServerTimestamp: false,
      );
      expect(map['earnings_paisa'], equals(112500));
      expect(map['applicable_rate_paisa'], equals(75000));
      expect(map['work_amount'], equals('1.5'));
      expect(map['household_id'], equals('hh-1'));
      expect(map['client_id'], equals('client-we-1'));

      final restored = FirestoreMappers.workEntryFromFirestore(map);
      expect(restored.id, equals(entry.id));
      expect(restored.householdId, equals(entry.householdId));
      expect(restored.earnings.inPaisa, equals(112500));
      expect(restored.applicableRate.inPaisa, equals(75000));
      expect(restored.workAmount.toString(), equals('1.5'));
      expect(restored.syncStatus, equals(SyncStatus.synced));
    });

    test('PaymentEntry round-trip preserves amount paisa and status', () {
      final payment = PaymentEntry(
        id: 'pe-1',
        householdId: 'hh-1',
        workerId: 'w-1',
        paymentDate: testDate,
        amount: Money.fromPaisa(50000),
        paymentType: PaymentType.payment,
        notes: 'Advance cash',
        status: PaymentEntryStatus.active,
        createdAt: testDate,
        updatedAt: testDate,
        createdBy: 'user-uid-1',
        syncStatus: SyncStatus.pending,
        clientId: 'client-pe-1',
      );

      final map = FirestoreMappers.paymentEntryToFirestore(
        payment,
        includeServerTimestamp: false,
      );
      expect(map['amount_paisa'], equals(50000));
      expect(map['payment_type'], equals('payment'));

      final restored = FirestoreMappers.paymentEntryFromFirestore(map);
      expect(restored.amount.inPaisa, equals(50000));
      expect(restored.paymentType, equals(PaymentType.payment));
      expect(restored.syncStatus, equals(SyncStatus.synced));
    });

    test('Worker and WorkType round-trip correctly', () {
      final worker = Worker(
        id: 'w-1',
        householdId: 'hh-1',
        name: 'Ram Bahadur',
        phone: '9800000000',
        openingBalance: Money.fromPaisa(15000),
        isActive: true,
        createdAt: testDate,
        updatedAt: testDate,
        syncStatus: SyncStatus.pending,
        clientId: 'client-w-1',
      );

      final wMap = FirestoreMappers.workerToFirestore(
        worker,
        includeServerTimestamp: false,
      );
      final wRestored = FirestoreMappers.workerFromFirestore(wMap);
      expect(wRestored.name, equals('Ram Bahadur'));
      expect(wRestored.openingBalance.inPaisa, equals(15000));

      final workType = WorkType(
        id: 'wt-1',
        householdId: 'hh-1',
        nameEn: 'Plowing',
        nameNe: 'जोत्ने',
        defaultRate: Money.fromPaisa(80000),
        unitLabelEn: 'day',
        unitLabelNe: 'दिन',
        isActive: true,
        createdAt: testDate,
        updatedAt: testDate,
        syncStatus: SyncStatus.pending,
        clientId: 'client-wt-1',
      );

      final wtMap = FirestoreMappers.workTypeToFirestore(
        workType,
        includeServerTimestamp: false,
      );
      final wtRestored = FirestoreMappers.workTypeFromFirestore(wtMap);
      expect(wtRestored.nameEn, equals('Plowing'));
      expect(wtRestored.defaultRate.inPaisa, equals(80000));
    });

    test('AuditEvent and HouseholdUser round-trip correctly', () {
      final audit = AuditEvent(
        id: 'audit-1',
        householdId: 'hh-1',
        entityType: 'Worker',
        entityId: 'w-1',
        action: AuditAction.create,
        performedBy: 'owner-1',
        timestamp: testDate,
        beforeSnapshot: null,
        afterSnapshot: '{"name":"Ram"}',
        syncStatus: SyncStatus.pending,
      );

      final aMap = FirestoreMappers.auditEventToFirestore(
        audit,
        includeServerTimestamp: false,
      );
      final aRestored = FirestoreMappers.auditEventFromFirestore(aMap);
      expect(aRestored.action, equals(AuditAction.create));
      expect(aRestored.afterSnapshot, equals('{"name":"Ram"}'));

      final user = HouseholdUser(
        id: 'hu-1',
        householdId: 'hh-1',
        authUid: 'uid-1',
        email: 'user@example.com',
        displayName: 'Test User',
        role: UserRole.owner,
        isActive: true,
        createdAt: testDate,
        updatedAt: testDate,
        syncStatus: SyncStatus.pending,
      );

      final uMap = FirestoreMappers.householdUserToFirestore(
        user,
        includeServerTimestamp: false,
      );
      final uRestored = FirestoreMappers.householdUserFromFirestore(uMap);
      expect(uRestored.role, equals(UserRole.owner));
      expect(uRestored.email, equals('user@example.com'));
    });
  });
}
