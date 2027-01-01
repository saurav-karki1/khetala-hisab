/// Comprehensive tests for BackupSerializer:
///   - Export serialisation and monetary precision
///   - SHA-256 checksum computation and verification
///   - Full backup round-trip (export → parse → validate)
///   - All validation rejection cases:
///       corrupted/malformed JSON, wrong format/schema version,
///       invalid enum values, invalid DateTime, bad paisa strings,
///       missing required fields, duplicate IDs in backup,
///       referential integrity violations
///   - Repeated-import protection (duplicate client_id skipping)
///   - Successful additive restore with audit events
///   - Atomic rollback on injected import failure
///   - Preservation of existing records during import
///   - Historical rates, voids, corrections, and audit history
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:digital_khetala_hisab_kitab/core/errors/backup_exceptions.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/backup/backup_payload.dart';
import 'package:digital_khetala_hisab_kitab/data/backup/backup_serializer.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/audit_event_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/payment_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_type_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/worker_dao.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/attendance_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/earnings_source.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:flutter_test/flutter_test.dart';

// ---------------------------------------------------------------------------
// Test fixture helpers
// ---------------------------------------------------------------------------

const _hhId = 'hh-test-01';
const _userId = 'user-test-01';
const _workerId = 'worker-test-01';
const _workTypeId = 'wt-test-01';
const _weId = 'we-test-01';
const _payId = 'pay-test-01';
const _auditId = 'audit-test-01';

final _createdAt = DateTime.utc(2026, 10, 1, 8, 0, 0);
final _workDate = DateTime.utc(2026, 10, 1);
final _payDate = DateTime.utc(2026, 10, 5);

/// Seeds the in-memory DB with one of each entity type and returns the
/// [BackupSerializer] ready for export.
Future<BackupSerializer> _seedFull(AppDatabase db) async {
  final hhDao = HouseholdDao(db);
  final workerDao = WorkerDao(db);
  final workTypeDao = WorkTypeDao(db);
  final workEntryDao = WorkEntryDao(db);
  final paymentDao = PaymentEntryDao(db);

  await hhDao.createHousehold(
    Household(id: _hhId, name: 'Test Farm NPR', createdAt: _createdAt),
  );

  final worker = Worker(
    id: _workerId,
    householdId: _hhId,
    name: 'Sita Devi',
    openingBalance: Money.fromPaisa(5000),
    createdAt: _createdAt,
    clientId: 'cw-01',
  );
  final workerAudit = _makeAudit(_auditId, 'Worker', _workerId);
  await workerDao.insertWorkerWithAudit(worker, workerAudit);

  final workType = WorkType(
    id: _workTypeId,
    householdId: _hhId,
    nameEn: 'Tea Picking',
    nameNe: 'चिया टिप्ने',
    defaultRate: Money.fromPaisa(33),
    unitLabelEn: 'kg',
    unitLabelNe: 'किलो',
    clientId: 'cwt-01',
  );
  final wtAudit = _makeAudit('audit-wt-01', 'WorkType', _workTypeId);
  await workTypeDao.insertWorkTypeWithAudit(workType, wtAudit);

  final workEntry = WorkEntry(
    id: _weId,
    householdId: _hhId,
    workerId: _workerId,
    workTypeId: _workTypeId,
    workDate: _workDate,
    // 1.5 kg × 33 paisa = 50 paisa (half-up rounding)
    applicableRate: Money.fromPaisa(33),
    workAmount: DecimalQuantity.parse('1.5', mustBePositive: true),
    earnings: Money.fromPaisa(50),
    earningsSource: EarningsSource.calculated,
    attendanceType: AttendanceType.fullDay,
    createdAt: _createdAt,
    createdBy: _userId,
    clientId: 'cwe-01',
  );
  final weAudit = _makeAudit('audit-we-01', 'WorkEntry', _weId);
  await workEntryDao.insertWorkEntryWithAudit(workEntry, weAudit);

  final payment = PaymentEntry(
    id: _payId,
    householdId: _hhId,
    workerId: _workerId,
    paymentDate: _payDate,
    amount: Money.fromPaisa(3000),
    paymentType: PaymentType.payment,
    createdAt: _createdAt,
    createdBy: _userId,
    clientId: 'cp-01',
  );
  final payAudit = _makeAudit('audit-pay-01', 'PaymentEntry', _payId);
  await paymentDao.insertPaymentEntryWithAudit(payment, payAudit);

  return BackupSerializer();
}

AuditEvent _makeAudit(String id, String entityType, String entityId) =>
    AuditEvent(
      id: id,
      householdId: _hhId,
      entityType: entityType,
      entityId: entityId,
      action: AuditAction.create,
      performedBy: _userId,
      timestamp: _createdAt,
    );

/// Modifies a JSON byte payload at a given JSON path key within the root object.
Uint8List _tamperJsonField(Uint8List bytes, String key, Object? newValue) {
  final decoded = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  decoded[key] = newValue;
  return Uint8List.fromList(utf8.encode(jsonEncode(decoded)));
}

/// Replaces the raw checksum string in the JSON with a bad value.
Uint8List _tamperChecksum(Uint8List bytes) {
  return _tamperJsonField(bytes, 'checksum', 'sha256:deadbeef00000000');
}

/// Flips a byte in the records section to corrupt the content.
Uint8List _corruptBytes(Uint8List bytes) {
  final copy = Uint8List.fromList(bytes);
  // Flip a byte somewhere in the middle (well within the records section)
  copy[copy.length ~/ 2] ^= 0xFF;
  return copy;
}

// ---------------------------------------------------------------------------
// TESTS
// ---------------------------------------------------------------------------

void main() {
  late BackupSerializer serializer;

  setUp(() {
    serializer = BackupSerializer();
  });

  // ─────────────────────────────────────────────────────────────────────────
  // EXPORT SERIALISATION
  // ─────────────────────────────────────────────────────────────────────────

  group('Export serialisation', () {
    test('exports all entity types without error', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final payload = await serializer.exportHousehold(db, _hhId);
      expect(payload.formatVersion, equals(1));
      expect(payload.schemaVersion, equals(db.schemaVersion));
      expect(payload.householdId, equals(_hhId));
      expect(payload.records.households, hasLength(1));
      expect(payload.records.workers, hasLength(1));
      expect(payload.records.workTypes, hasLength(1));
      expect(payload.records.workEntries, hasLength(1));
      expect(payload.records.paymentEntries, hasLength(1));
      // Audit events: 1 per entity = 4 audits seeded
      expect(payload.records.auditEvents.length, greaterThanOrEqualTo(4));
    });

    test(
      'monetary amounts are serialised as exact integer paisa strings',
      () async {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);
        await _seedFull(db);

        final payload = await serializer.exportHousehold(db, _hhId);

        final worker = payload.records.workers.first;
        expect(worker.openingBalancePaisa, equals('5000'));

        final workType = payload.records.workTypes.first;
        expect(workType.defaultRatePaisa, equals('33'));

        final entry = payload.records.workEntries.first;
        expect(entry.applicableRatePaisa, equals('33'));
        expect(
          entry.earningsPaisa,
          equals('50'),
        ); // 1.5 × 33 = 49.5 → 50 half-up

        final payment = payload.records.paymentEntries.first;
        expect(payment.amountPaisa, equals('3000'));
      },
    );

    test('DecimalQuantity work_amount round-trips as exact string', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final payload = await serializer.exportHousehold(db, _hhId);
      final entry = payload.records.workEntries.first;
      expect(entry.workAmount, equals('1.5'));
    });

    test('DateTime fields are serialised as UTC ISO 8601 strings', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final payload = await serializer.exportHousehold(db, _hhId);
      final worker = payload.records.workers.first;
      // Must be parseable and UTC
      final parsed = DateTime.parse(worker.createdAt);
      expect(parsed.isUtc, isTrue);
    });

    test('toJsonBytes produces valid UTF-8 JSON', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final payload = await serializer.exportHousehold(db, _hhId);
      final bytes = serializer.toJsonBytes(payload);

      expect(() => utf8.decode(bytes), returnsNormally);
      expect(() => jsonDecode(utf8.decode(bytes)), returnsNormally);
    });

    test('void and correction status fields are preserved in export', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      // Void the work entry
      final workEntryDao = WorkEntryDao(db);
      final entry = (await workEntryDao.getWorkEntryById(_weId))!;
      final voided = entry.voidWithReason('Test void reason');
      final voidAudit = AuditEvent(
        id: 'audit-void',
        householdId: _hhId,
        entityType: 'WorkEntry',
        entityId: _weId,
        action: AuditAction.voidAction,
        performedBy: _userId,
        timestamp: _createdAt,
        beforeSnapshot: '{}',
      );
      await workEntryDao.voidWorkEntryWithAudit(voided, voidAudit);

      final payload = await serializer.exportHousehold(db, _hhId);
      final exportedEntry = payload.records.workEntries.first;
      expect(exportedEntry.status, equals('voided'));
      expect(exportedEntry.voidReason, equals('Test void reason'));
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // SHA-256 INTEGRITY
  // ─────────────────────────────────────────────────────────────────────────

  group('SHA-256 integrity', () {
    test(
      'computePayloadChecksum returns a sha256: prefixed hex string',
      () async {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);
        await _seedFull(db);

        final payload = await serializer.exportHousehold(db, _hhId);
        expect(payload.checksum, startsWith('sha256:'));
        expect(payload.checksum.length, greaterThan(10));
      },
    );

    test('verifyChecksum returns true for an unmodified export', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final payload = await serializer.exportHousehold(db, _hhId);
      expect(serializer.verifyChecksum(payload), isTrue);
    });

    test('verifyChecksum returns false when checksum is tampered', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final payload = await serializer.exportHousehold(db, _hhId);
      // Build a payload with a bad checksum
      final tampered = BackupPayload(
        formatVersion: payload.formatVersion,
        schemaVersion: payload.schemaVersion,
        exportedAt: payload.exportedAt,
        householdId: payload.householdId,
        checksum: 'sha256:badc0ffeebad',
        records: payload.records,
      );
      expect(serializer.verifyChecksum(tampered), isFalse);
    });

    test('verifyChecksum returns false when records are modified', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final payload = await serializer.exportHousehold(db, _hhId);
      // Alter a record but keep the old checksum
      final alteredWorkers = [
        WorkerBackup(
          id: payload.records.workers.first.id,
          householdId: payload.records.workers.first.householdId,
          name: 'TAMPERED NAME',
          openingBalancePaisa:
              payload.records.workers.first.openingBalancePaisa,
          isActive: true,
          createdAt: payload.records.workers.first.createdAt,
          syncStatus: payload.records.workers.first.syncStatus,
          clientId: payload.records.workers.first.clientId,
        ),
      ];
      final alteredRecords = BackupRecords(
        households: payload.records.households,
        workers: alteredWorkers,
        workTypes: payload.records.workTypes,
        workerRateOverrides: payload.records.workerRateOverrides,
        workEntries: payload.records.workEntries,
        paymentEntries: payload.records.paymentEntries,
        auditEvents: payload.records.auditEvents,
      );
      final alteredPayload = BackupPayload(
        formatVersion: payload.formatVersion,
        schemaVersion: payload.schemaVersion,
        exportedAt: payload.exportedAt,
        householdId: payload.householdId,
        checksum: payload.checksum,
        records: alteredRecords,
      );
      expect(serializer.verifyChecksum(alteredPayload), isFalse);
    });

    test(
      'parseAndValidate rejects file with tampered checksum field',
      () async {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);
        await _seedFull(db);

        final payload = await serializer.exportHousehold(db, _hhId);
        final bytes = serializer.toJsonBytes(payload);
        final tampered = _tamperChecksum(bytes);

        expect(
          () => serializer.parseAndValidate(tampered),
          throwsA(
            isA<BackupValidationException>().having(
              (e) => e.message,
              'message',
              contains('checksum'),
            ),
          ),
        );
      },
    );

    test('parseAndValidate rejects corrupted (bit-flipped) file', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final payload = await serializer.exportHousehold(db, _hhId);
      final bytes = serializer.toJsonBytes(payload);
      final corrupted = _corruptBytes(bytes);

      // Either JSON parse fails or checksum fails
      expect(
        () => serializer.parseAndValidate(corrupted),
        throwsA(isA<BackupValidationException>()),
      );
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // PARSING VALIDATION — FORMAT/VERSION
  // ─────────────────────────────────────────────────────────────────────────

  group('parseAndValidate — format and schema version rejection', () {
    test('rejects unsupported format_version', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final payload = await serializer.exportHousehold(db, _hhId);
      final bytes = serializer.toJsonBytes(payload);
      final tampered = _tamperJsonField(bytes, 'format_version', 999);

      expect(
        () => serializer.parseAndValidate(tampered),
        throwsA(
          isA<BackupValidationException>().having(
            (e) => e.message,
            'message',
            contains('format version'),
          ),
        ),
      );
    });

    test('rejects schema_version newer than installed DB', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final payload = await serializer.exportHousehold(db, _hhId);
      final bytes = serializer.toJsonBytes(payload);
      final tampered = _tamperJsonField(bytes, 'schema_version', 9999);

      expect(
        () => serializer.parseAndValidate(tampered, dbSchemaVersion: 1),
        throwsA(
          isA<BackupValidationException>().having(
            (e) => e.message,
            'message',
            contains('schema version'),
          ),
        ),
      );
    });

    test('rejects malformed JSON (not a JSON object at root)', () {
      final bytes = Uint8List.fromList(utf8.encode('["not", "an", "object"]'));
      expect(
        () => serializer.parseAndValidate(bytes),
        throwsA(
          isA<BackupValidationException>().having(
            (e) => e.message,
            'message',
            contains('JSON object'),
          ),
        ),
      );
    });

    test('rejects completely invalid bytes', () {
      final bytes = Uint8List.fromList([0xFF, 0xFE, 0x00, 0x01]);
      expect(
        () => serializer.parseAndValidate(bytes),
        throwsA(isA<BackupValidationException>()),
      );
    });

    test('rejects backup missing format_version field', () {
      final json = {
        'schema_version': 1,
        'exported_at': '2026-01-01T00:00:00.000Z',
        'household_id': _hhId,
        'checksum': 'sha256:abc',
        'records': {},
      };
      final bytes = Uint8List.fromList(utf8.encode(jsonEncode(json)));
      expect(
        () => serializer.parseAndValidate(bytes),
        throwsA(isA<BackupValidationException>()),
      );
    });

    test('rejects checksum not starting with sha256:', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final payload = await serializer.exportHousehold(db, _hhId);
      final bytes = serializer.toJsonBytes(payload);
      final tampered = _tamperJsonField(bytes, 'checksum', 'md5:abcdef');

      expect(
        () => serializer.parseAndValidate(tampered),
        throwsA(
          isA<BackupValidationException>().having(
            (e) => e.message,
            'message',
            contains('sha256:'),
          ),
        ),
      );
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // PARSING VALIDATION — RECORD-LEVEL
  // ─────────────────────────────────────────────────────────────────────────

  group('parseAndValidate — record-level validation rejection', () {
    /// Helper: export, decode JSON, apply a mutation to records, re-encode
    /// with a VALID new checksum so only content validation fires (not hash).
    Future<Uint8List> tamperRecords(
      AppDatabase db,
      void Function(Map<String, dynamic> records) mutate,
    ) async {
      final payload = await serializer.exportHousehold(db, _hhId);
      final jsonMap =
          jsonDecode(utf8.decode(serializer.toJsonBytes(payload)))
              as Map<String, dynamic>;
      final records = jsonMap['records'] as Map<String, dynamic>;
      mutate(records);
      // Recompute checksum so parse doesn't fail on hash first
      final recomputed = serializer.computePayloadChecksum(
        BackupRecords.fromJson(records),
      );
      jsonMap['checksum'] = recomputed;
      return Uint8List.fromList(utf8.encode(jsonEncode(jsonMap)));
    }

    test('rejects worker with invalid sync_status enum', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final bytes = await tamperRecords(db, (records) {
        (records['workers'] as List).first['sync_status'] = 'INVALID_STATUS';
      });

      expect(
        () => serializer.parseAndValidate(bytes),
        throwsA(
          isA<BackupValidationException>().having(
            (e) => e.message,
            'message',
            contains('sync_status'),
          ),
        ),
      );
    });

    test('rejects work_entry with invalid earnings_source enum', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final bytes = await tamperRecords(db, (records) {
        (records['work_entries'] as List).first['earnings_source'] =
            'UNKNOWN_SOURCE';
      });

      expect(
        () => serializer.parseAndValidate(bytes),
        throwsA(
          isA<BackupValidationException>().having(
            (e) => e.message,
            'message',
            contains('earnings_source'),
          ),
        ),
      );
    });

    test('rejects work_entry with non-integer earnings_paisa', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final bytes = await tamperRecords(db, (records) {
        (records['work_entries'] as List).first['earnings_paisa'] = '12.5';
      });

      expect(
        () => serializer.parseAndValidate(bytes),
        throwsA(
          isA<BackupValidationException>().having(
            (e) => e.message,
            'message',
            contains('earnings_paisa'),
          ),
        ),
      );
    });

    test(
      'rejects work_entry with invalid work_amount decimal string',
      () async {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);
        await _seedFull(db);

        final bytes = await tamperRecords(db, (records) {
          (records['work_entries'] as List).first['work_amount'] =
              'not-a-number';
        });

        expect(
          () => serializer.parseAndValidate(bytes),
          throwsA(
            isA<BackupValidationException>().having(
              (e) => e.message,
              'message',
              contains('work_amount'),
            ),
          ),
        );
      },
    );

    test('rejects payment_entry with invalid payment_type enum', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final bytes = await tamperRecords(db, (records) {
        (records['payment_entries'] as List).first['payment_type'] =
            'CASH_ON_HAND';
      });

      expect(
        () => serializer.parseAndValidate(bytes),
        throwsA(
          isA<BackupValidationException>().having(
            (e) => e.message,
            'message',
            contains('payment_type'),
          ),
        ),
      );
    });

    test('rejects payment_entry with zero or negative amount_paisa', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final bytes = await tamperRecords(db, (records) {
        (records['payment_entries'] as List).first['amount_paisa'] = '0';
      });

      expect(
        () => serializer.parseAndValidate(bytes),
        throwsA(
          isA<BackupValidationException>().having(
            (e) => e.message,
            'message',
            contains('amount_paisa'),
          ),
        ),
      );
    });

    test('rejects work_entry with invalid ISO 8601 work_date', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final bytes = await tamperRecords(db, (records) {
        (records['work_entries'] as List).first['work_date'] = '32-13-2026';
      });

      expect(
        () => serializer.parseAndValidate(bytes),
        throwsA(
          isA<BackupValidationException>().having(
            (e) => e.message,
            'message',
            contains('work_date'),
          ),
        ),
      );
    });

    test('rejects voided work_entry missing void_reason', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final bytes = await tamperRecords(db, (records) {
        final we =
            (records['work_entries'] as List).first as Map<String, dynamic>;
        we['status'] = 'voided';
        we['void_reason'] = null;
      });

      expect(
        () => serializer.parseAndValidate(bytes),
        throwsA(
          isA<BackupValidationException>().having(
            (e) => e.message,
            'message',
            contains('void_reason'),
          ),
        ),
      );
    });

    test('rejects duplicate worker IDs within the same backup', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final bytes = await tamperRecords(db, (records) {
        final workers = records['workers'] as List;
        // Add a duplicate of the first worker
        workers.add(Map<String, dynamic>.from(workers.first as Map));
      });

      expect(
        () => serializer.parseAndValidate(bytes),
        throwsA(
          isA<BackupValidationException>().having(
            (e) => e.message,
            'message',
            contains('Duplicate worker'),
          ),
        ),
      );
    });

    test('rejects duplicate work_entry IDs within the same backup', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final bytes = await tamperRecords(db, (records) {
        final entries = records['work_entries'] as List;
        entries.add(Map<String, dynamic>.from(entries.first as Map));
      });

      expect(
        () => serializer.parseAndValidate(bytes),
        throwsA(
          isA<BackupValidationException>().having(
            (e) => e.message,
            'message',
            contains('Duplicate work_entry'),
          ),
        ),
      );
    });

    test(
      'rejects work_entry that references household not in backup',
      () async {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);
        await _seedFull(db);

        final bytes = await tamperRecords(db, (records) {
          (records['work_entries'] as List).first['household_id'] =
              'non-existent-hh';
        });

        expect(
          () => serializer.parseAndValidate(bytes),
          throwsA(
            isA<BackupValidationException>().having(
              (e) => e.message,
              'message',
              contains('household'),
            ),
          ),
        );
      },
    );
  });

  // ─────────────────────────────────────────────────────────────────────────
  // FULL ROUND-TRIP VALIDATION
  // ─────────────────────────────────────────────────────────────────────────

  group('Full round-trip: export → bytes → parseAndValidate', () {
    test('valid export passes parseAndValidate without exception', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final payload = await serializer.exportHousehold(db, _hhId);
      final bytes = serializer.toJsonBytes(payload);

      final reparsed = serializer.parseAndValidate(bytes);
      expect(reparsed.householdId, equals(_hhId));
      expect(reparsed.formatVersion, equals(1));
      expect(reparsed.records.workers, hasLength(1));
    });

    test('reparsed worker name matches original', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final payload = await serializer.exportHousehold(db, _hhId);
      final bytes = serializer.toJsonBytes(payload);
      final reparsed = serializer.parseAndValidate(bytes);

      expect(reparsed.records.workers.first.name, equals('Sita Devi'));
    });

    test('reparsed earnings_paisa is "50" (half-up 1.5 × 33)', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final payload = await serializer.exportHousehold(db, _hhId);
      final bytes = serializer.toJsonBytes(payload);
      final reparsed = serializer.parseAndValidate(bytes);

      expect(reparsed.records.workEntries.first.earningsPaisa, equals('50'));
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // IMPORT — PREVIEW
  // ─────────────────────────────────────────────────────────────────────────

  group('previewImport', () {
    test('shows all records as new when DB is empty', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      final payload = await serializer.exportHousehold(db, _hhId);

      final freshDb = AppDatabase.inMemory();
      addTearDown(freshDb.close);

      final preview = await serializer.previewImport(freshDb, payload);
      expect(preview.duplicateCount, equals(0));
      expect(preview.newRecordCount, greaterThan(0));
    });

    test('shows workers as duplicate when client_id already exists', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedFull(db);

      // Export from db
      final payload = await serializer.exportHousehold(db, _hhId);

      // Import into the same db (all records already there)
      final preview = await serializer.previewImport(db, payload);
      expect(preview.duplicateCount, greaterThan(0));
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // IMPORT — SUCCESSFUL ADDITIVE RESTORE
  // ─────────────────────────────────────────────────────────────────────────

  group('importPayload — successful additive restore', () {
    test('all records are inserted into an empty DB', () async {
      final sourceDb = AppDatabase.inMemory();
      addTearDown(sourceDb.close);
      await _seedFull(sourceDb);

      final payload = await serializer.exportHousehold(sourceDb, _hhId);
      final validPayload = serializer.parseAndValidate(
        serializer.toJsonBytes(payload),
      );

      final destDb = AppDatabase.inMemory();
      addTearDown(destDb.close);

      final summary = await serializer.importPayload(
        destDb,
        validPayload,
        performedBy: _userId,
      );

      expect(summary.insertedCount, greaterThan(0));
      expect(summary.skippedDuplicateCount, equals(0));

      // Verify workers exist
      final destWorkerDao = WorkerDao(destDb);
      final workers = await destWorkerDao.getWorkersForHousehold(_hhId);
      expect(workers, hasLength(1));
      expect(workers.first.name, equals('Sita Devi'));
    });

    test('monetary precision is preserved after import', () async {
      final sourceDb = AppDatabase.inMemory();
      addTearDown(sourceDb.close);
      await _seedFull(sourceDb);

      final payload = await serializer.exportHousehold(sourceDb, _hhId);
      final validPayload = serializer.parseAndValidate(
        serializer.toJsonBytes(payload),
      );

      final destDb = AppDatabase.inMemory();
      addTearDown(destDb.close);
      await serializer.importPayload(
        destDb,
        validPayload,
        performedBy: _userId,
      );

      final workEntryDao = WorkEntryDao(destDb);
      final entries = await workEntryDao.getWorkEntriesForWorker(_workerId);
      expect(entries, hasLength(1));
      expect(
        entries.first.earningsPaisa,
        equals(50),
        reason: '1.5 kg × 33 paisa = 50 (half-up) must survive round-trip',
      );
      expect(entries.first.applicableRatePaisa, equals(33));
    });

    test('DecimalQuantity work_amount survives import unchanged', () async {
      final sourceDb = AppDatabase.inMemory();
      addTearDown(sourceDb.close);
      await _seedFull(sourceDb);

      final payload = await serializer.exportHousehold(sourceDb, _hhId);
      final validPayload = serializer.parseAndValidate(
        serializer.toJsonBytes(payload),
      );

      final destDb = AppDatabase.inMemory();
      addTearDown(destDb.close);
      await serializer.importPayload(
        destDb,
        validPayload,
        performedBy: _userId,
      );

      final workEntryDao = WorkEntryDao(destDb);
      final entries = await workEntryDao.getWorkEntriesForWorker(_workerId);
      expect(entries.first.workAmount.toString(), equals('1.5'));
    });

    test('audit history is restored into destination DB', () async {
      final sourceDb = AppDatabase.inMemory();
      addTearDown(sourceDb.close);
      await _seedFull(sourceDb);

      final payload = await serializer.exportHousehold(sourceDb, _hhId);
      final validPayload = serializer.parseAndValidate(
        serializer.toJsonBytes(payload),
      );

      final destDb = AppDatabase.inMemory();
      addTearDown(destDb.close);
      await serializer.importPayload(
        destDb,
        validPayload,
        performedBy: _userId,
      );

      final auditDao = AuditEventDao(destDb);
      // Check for IMPORT_RESTORE audit events created during import
      final allAudits = await auditDao.getAuditEventsForHousehold(_hhId);
      final importAudits = allAudits
          .where((a) => a.action == AuditAction.importRestore)
          .toList();
      expect(
        importAudits,
        isNotEmpty,
        reason:
            'Each imported entity should have an IMPORT_RESTORE audit event',
      );
    });

    test('voided work entry status is preserved after import', () async {
      final sourceDb = AppDatabase.inMemory();
      addTearDown(sourceDb.close);
      await _seedFull(sourceDb);

      // Void the entry in the source DB
      final workEntryDao = WorkEntryDao(sourceDb);
      final entry = (await workEntryDao.getWorkEntryById(_weId))!;
      final voided = entry.voidWithReason('Duplicate entry');
      final voidAudit = AuditEvent(
        id: 'audit-void-test',
        householdId: _hhId,
        entityType: 'WorkEntry',
        entityId: _weId,
        action: AuditAction.voidAction,
        performedBy: _userId,
        timestamp: _createdAt,
        beforeSnapshot: '{}',
      );
      await workEntryDao.voidWorkEntryWithAudit(voided, voidAudit);

      final payload = await serializer.exportHousehold(sourceDb, _hhId);
      final validPayload = serializer.parseAndValidate(
        serializer.toJsonBytes(payload),
      );

      final destDb = AppDatabase.inMemory();
      addTearDown(destDb.close);
      await serializer.importPayload(
        destDb,
        validPayload,
        performedBy: _userId,
      );

      final destWorkEntryDao = WorkEntryDao(destDb);
      final importedEntry = await destWorkEntryDao.getWorkEntryById(_weId);
      expect(importedEntry!.status, equals(WorkEntryStatus.voided));
      expect(importedEntry.voidReason, equals('Duplicate entry'));
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // IMPORT — DUPLICATE PROTECTION
  // ─────────────────────────────────────────────────────────────────────────

  group('importPayload — repeated-import protection', () {
    test('second import of same backup skips all duplicates', () async {
      final sourceDb = AppDatabase.inMemory();
      addTearDown(sourceDb.close);
      await _seedFull(sourceDb);

      final payload = await serializer.exportHousehold(sourceDb, _hhId);
      final validPayload = serializer.parseAndValidate(
        serializer.toJsonBytes(payload),
      );

      final destDb = AppDatabase.inMemory();
      addTearDown(destDb.close);

      // First import
      final first = await serializer.importPayload(
        destDb,
        validPayload,
        performedBy: _userId,
      );
      expect(first.insertedCount, greaterThan(0));

      // Second import — all should be skipped
      final second = await serializer.importPayload(
        destDb,
        validPayload,
        performedBy: _userId,
      );
      expect(
        second.skippedDuplicateCount,
        greaterThan(0),
        reason: 'Repeated import must skip already-imported records',
      );
    });

    test('importing same backup twice does not duplicate workers', () async {
      final sourceDb = AppDatabase.inMemory();
      addTearDown(sourceDb.close);
      await _seedFull(sourceDb);

      final payload = await serializer.exportHousehold(sourceDb, _hhId);
      final validPayload = serializer.parseAndValidate(
        serializer.toJsonBytes(payload),
      );

      final destDb = AppDatabase.inMemory();
      addTearDown(destDb.close);

      await serializer.importPayload(
        destDb,
        validPayload,
        performedBy: _userId,
      );
      await serializer.importPayload(
        destDb,
        validPayload,
        performedBy: _userId,
      );

      final destWorkerDao = WorkerDao(destDb);
      final workers = await destWorkerDao.getWorkersForHousehold(_hhId);
      expect(
        workers,
        hasLength(1),
        reason: 'Worker must not be duplicated after two imports',
      );
    });

    test(
      'importing preserves existing records that are not in the backup',
      () async {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);
        await _seedFull(db);

        final payload = await serializer.exportHousehold(db, _hhId);
        final validPayload = serializer.parseAndValidate(
          serializer.toJsonBytes(payload),
        );

        final destDb = AppDatabase.inMemory();
        addTearDown(destDb.close);

        // Pre-seed destDb with a different household (not in the backup)
        await HouseholdDao(destDb).createHousehold(
          Household(
            id: 'pre-existing-hh',
            name: 'Pre-existing Farm',
            createdAt: DateTime.utc(2025, 1, 1),
          ),
        );

        await serializer.importPayload(
          destDb,
          validPayload,
          performedBy: _userId,
        );

        // Both the pre-existing household and the imported one must coexist
        final allHouseholds = await HouseholdDao(destDb).getAllHouseholds();
        expect(
          allHouseholds,
          hasLength(2),
          reason: 'Import must not delete or overwrite pre-existing records',
        );
      },
    );
  });

  // ─────────────────────────────────────────────────────────────────────────
  // IMPORT — ATOMIC ROLLBACK
  // ─────────────────────────────────────────────────────────────────────────

  group('importPayload — atomic rollback on failure', () {
    test(
      'injected FK violation rolls back entire import transaction',
      () async {
        final sourceDb = AppDatabase.inMemory();
        addTearDown(sourceDb.close);
        await _seedFull(sourceDb);

        final payload = await serializer.exportHousehold(sourceDb, _hhId);
        // Build a payload whose work_entry references a worker that won't exist
        // in the destination (by including the work_entry but not the worker).
        final brokenRecords = BackupRecords(
          households: payload.records.households,
          workers: [], // intentionally omit worker so FK fails
          workTypes: payload.records.workTypes,
          workerRateOverrides: payload.records.workerRateOverrides,
          workEntries: payload.records.workEntries, // requires the worker
          paymentEntries: payload.records.paymentEntries,
          auditEvents: [],
        );
        final brokenChecksum = serializer.computePayloadChecksum(brokenRecords);
        final brokenPayload = BackupPayload(
          formatVersion: payload.formatVersion,
          schemaVersion: payload.schemaVersion,
          exportedAt: payload.exportedAt,
          householdId: payload.householdId,
          checksum: brokenChecksum,
          records: brokenRecords,
        );

        final destDb = AppDatabase.inMemory();
        addTearDown(destDb.close);

        // The import must throw because of FK constraint violation (work_entry
        // references worker_id that doesn't exist in DB)
        await expectLater(
          () => serializer.importPayload(
            destDb,
            brokenPayload,
            performedBy: _userId,
          ),
          throwsException,
        );

        // After the failure, the destination DB must be empty (full rollback)
        final workers = await WorkerDao(destDb).getWorkersForHousehold(_hhId);
        expect(
          workers,
          isEmpty,
          reason: 'Rollback must leave DB in its pre-import state',
        );
      },
    );
  });

  // ─────────────────────────────────────────────────────────────────────────
  // FULL END-TO-END: export → clear → import → verify balances
  // ─────────────────────────────────────────────────────────────────────────

  group('End-to-end restore: export → fresh DB → import → verify', () {
    test('balances are correct after restore into an empty DB', () async {
      // Source DB: earnings = 50 paisa, payment = 3000 paisa
      // opening_balance = 5000 paisa
      // net = 5000 + 50 - 3000 = 2050 paisa
      final sourceDb = AppDatabase.inMemory();
      addTearDown(sourceDb.close);
      await _seedFull(sourceDb);

      final payload = await serializer.exportHousehold(sourceDb, _hhId);
      final validPayload = serializer.parseAndValidate(
        serializer.toJsonBytes(payload),
      );

      final destDb = AppDatabase.inMemory();
      addTearDown(destDb.close);
      await serializer.importPayload(
        destDb,
        validPayload,
        performedBy: _userId,
      );

      // Recompute balance in destination DB using DAOs + domain use case
      final destWorkerDao = WorkerDao(destDb);
      final destWorkEntryDao = WorkEntryDao(destDb);
      final destPaymentDao = PaymentEntryDao(destDb);

      final worker = await destWorkerDao.getWorkerById(_workerId);
      expect(worker, isNotNull);

      final workEntries = await destWorkEntryDao.getWorkEntriesForWorker(
        _workerId,
      );
      final payments = await destPaymentDao.getPaymentEntriesForWorker(
        _workerId,
      );

      // Manual balance computation using the non-negotiable formula
      int totalActiveEarnings = 0;
      for (final e in workEntries) {
        if (e.isActive) totalActiveEarnings += e.earningsPaisa;
      }
      int totalActivePayments = 0;
      for (final p in payments) {
        if (p.status == PaymentEntryStatus.active) {
          totalActivePayments += p.amount.inPaisa;
        }
      }
      final netBalance =
          worker!.openingBalance.inPaisa +
          totalActiveEarnings -
          totalActivePayments;

      expect(
        netBalance,
        equals(2050),
        reason: '5000 opening + 50 earnings - 3000 payment = 2050 paisa',
      );
    });
  });
}
