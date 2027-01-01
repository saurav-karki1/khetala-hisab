import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/audit_event_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/worker_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/services/household_binding_service.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/auth_user.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late HouseholdDao householdDao;
  late WorkerDao workerDao;
  late AuditEventDao auditDao;
  late HouseholdBindingService bindingService;

  const testHouseholdId = 'household-binding-01';
  const testUser = AuthUser(
    uid: 'firebase-uid-ramesh-123',
    email: 'ramesh@khetala.np',
    displayName: 'Ramesh Thapa',
    role: UserRole.owner,
  );

  setUp(() async {
    db = AppDatabase.inMemory();
    householdDao = HouseholdDao(db);
    workerDao = WorkerDao(db);
    auditDao = AuditEventDao(db);
    bindingService = HouseholdBindingService(db: db);

    // Seed default offline household
    final initialHousehold = Household(
      id: testHouseholdId,
      name: 'Ramesh Farm',
      ownerUserId: 'local-owner-01',
      createdAt: DateTime.utc(2026, 1, 1),
      syncStatus: SyncStatus.synced,
    );
    await householdDao.createHousehold(initialHousehold);
  });

  tearDown(() async {
    await db.close();
  });

  group('HouseholdBindingService - Core Ceremony', () {
    test(
      'successfully binds local household to Firebase AuthUser in a transaction',
      () async {
        final bindTime = DateTime.utc(2026, 3, 15, 10, 0, 0);

        final result = await bindingService.bindLocalHousehold(
          householdId: testHouseholdId,
          authUser: testUser,
          deviceId: 'device-android-001',
          timestamp: bindTime,
        );

        // 1. Returned household has updated owner and pending sync
        expect(result.id, equals(testHouseholdId));
        expect(result.ownerUserId, equals(testUser.uid));
        expect(result.syncStatus, equals(SyncStatus.pending));
        expect(result.updatedAt.toUtc(), equals(bindTime));

        // 2. Verified via HouseholdDao in database
        final persistedHousehold = await householdDao.getHouseholdById(
          testHouseholdId,
        );
        expect(persistedHousehold, isNotNull);
        expect(persistedHousehold!.ownerUserId, equals(testUser.uid));
        expect(persistedHousehold.syncStatus, equals(SyncStatus.pending));

        // 3. HouseholdUsers table contains owner row
        final member = await householdDao.getHouseholdUser(
          testHouseholdId,
          testUser.uid,
        );
        expect(member, isNotNull);
        expect(member!.authUid, equals(testUser.uid));
        expect(member.email, equals(testUser.email));
        expect(member.displayName, equals(testUser.displayName));
        expect(member.role, equals(UserRole.owner));
        expect(member.isActive, isTrue);
        expect(member.syncStatus, equals(SyncStatus.pending));

        // 4. AuditEvent recorded for householdLinked
        final auditEvents = await auditDao.getAuditEventsForHousehold(
          testHouseholdId,
        );
        expect(auditEvents.length, equals(1));
        final audit = auditEvents.first;
        expect(audit.action, equals(AuditAction.householdLinked));
        expect(audit.entityType, equals('Household'));
        expect(audit.entityId, equals(testHouseholdId));
        expect(audit.performedBy, equals(testUser.uid));
        expect(audit.beforeSnapshot, contains('local-owner-01'));
        expect(audit.afterSnapshot, contains(testUser.uid));
        expect(audit.afterSnapshot, contains('device-android-001'));
      },
    );

    test(
      're-binding is idempotent and updates existing member/device rows',
      () async {
        await bindingService.bindLocalHousehold(
          householdId: testHouseholdId,
          authUser: testUser,
          deviceId: 'device-android-001',
        );

        // Re-bind with updated display name
        const updatedUser = AuthUser(
          uid: 'firebase-uid-ramesh-123',
          email: 'ramesh.updated@khetala.np',
          displayName: 'Ramesh K. Thapa',
          role: UserRole.owner,
        );

        final secondResult = await bindingService.bindLocalHousehold(
          householdId: testHouseholdId,
          authUser: updatedUser,
          deviceId: 'device-android-001',
        );

        expect(secondResult.ownerUserId, equals(updatedUser.uid));

        final members = await householdDao.getHouseholdUsersForHousehold(
          testHouseholdId,
        );
        expect(
          members.length,
          equals(1),
          reason: 'Must not duplicate membership row',
        );
        expect(members.first.displayName, equals('Ramesh K. Thapa'));
      },
    );

    test(
      'preserves existing workers and financial records untouched',
      () async {
        // Seed a worker before linking
        final worker = Worker(
          id: 'worker-101',
          householdId: testHouseholdId,
          name: 'Bikram Sunar',
          openingBalance: Money.fromPaisa(50000),
          isActive: true,
          createdAt: DateTime.utc(2026, 1, 1),
          clientId: 'client-worker-101',
          syncStatus: SyncStatus.synced,
        );
        final createAudit = AuditEvent(
          id: 'audit-worker-101',
          householdId: testHouseholdId,
          entityType: 'Worker',
          entityId: worker.id,
          action: AuditAction.create,
          performedBy: 'local-owner-01',
          timestamp: DateTime.utc(2026, 1, 1),
        );
        await workerDao.insertWorkerWithAudit(worker, createAudit);

        // Execute binding ceremony
        await bindingService.bindLocalHousehold(
          householdId: testHouseholdId,
          authUser: testUser,
          deviceId: 'device-android-001',
        );

        // Verify worker remains completely unchanged
        final fetchedWorker = await workerDao.getWorkerById('worker-101');
        expect(fetchedWorker, isNotNull);
        expect(fetchedWorker!.name, equals('Bikram Sunar'));
        expect(fetchedWorker.openingBalance, equals(Money.fromPaisa(50000)));
        expect(fetchedWorker.householdId, equals(testHouseholdId));
        expect(fetchedWorker.clientId, equals('client-worker-101'));
      },
    );

    test(
      'throws ValidationException and aborts on missing household',
      () async {
        expect(
          () => bindingService.bindLocalHousehold(
            householdId: 'non-existent-household',
            authUser: testUser,
            deviceId: 'device-android-001',
          ),
          throwsA(isA<ValidationException>()),
        );
      },
    );

    test('validates inputs against empty values', () async {
      expect(
        () => bindingService.bindLocalHousehold(
          householdId: '',
          authUser: testUser,
          deviceId: 'device-001',
        ),
        throwsA(isA<ValidationException>()),
      );

      expect(
        () => bindingService.bindLocalHousehold(
          householdId: testHouseholdId,
          authUser: const AuthUser(
            uid: '',
            email: 'x@y.np',
            displayName: null,
            role: UserRole.owner,
          ),
          deviceId: 'device-001',
        ),
        throwsA(isA<ValidationException>()),
      );

      expect(
        () => bindingService.bindLocalHousehold(
          householdId: testHouseholdId,
          authUser: testUser,
          deviceId: '',
        ),
        throwsA(isA<ValidationException>()),
      );
    });
  });
}
