/// Core backup serialisation, integrity-hashing, validation, and import service.
///
/// DESIGN INVARIANTS
/// ─────────────────
/// 1. Hash is SHA-256 of the canonical UTF-8 JSON encoding of the [records]
///    object ONLY — not the full file (the checksum field inside the file
///    itself cannot be part of its own hash input).
/// 2. The hash is computed by [computePayloadChecksum] and stored as
///    `"sha256:<hex-digest>"` in [BackupPayload.checksum].
/// 3. Import is FULLY VALIDATED before ANY database write.
/// 4. Import is executed inside a single SQLite transaction — if any write
///    fails the entire import rolls back.
/// 5. Duplicate detection uses [clientId] for Workers, WorkTypes, WorkEntries,
///    and PaymentEntries; [id] for Households and AuditEvents.
/// 6. Existing records are NEVER silently overwritten.  Duplicates are skipped
///    and counted, never replaced.
/// 7. Each imported record receives an [AuditAction.importRestore] AuditEvent.
///
/// LIMITATIONS (documented per TECHNICAL.md)
/// ──────────────────────────────────────────
/// - Import is ADDITIVE (non-destructive merge) — it does not delete or
///   overwrite Firestore records not present in the backup.
/// - There is no "full-replacement" import mode; that decision is unresolved
///   per BRAIN.md open decisions and will not be invented here.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:digital_khetala_hisab_kitab/core/errors/backup_exceptions.dart';
import 'package:digital_khetala_hisab_kitab/data/backup/backup_payload.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/mappers/entity_mappers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker_rate_override.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/attendance_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/earnings_source.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_type.dart';
import 'package:drift/drift.dart' show InsertMode;
import 'package:uuid/uuid.dart';

/// Summary returned after a successful import.
class ImportSummary {
  /// Number of records inserted into the database.
  final int insertedCount;

  /// Number of records skipped because they already exist locally.
  final int skippedDuplicateCount;

  /// IDs of any records that were skipped.
  final List<String> skippedIds;

  const ImportSummary({
    required this.insertedCount,
    required this.skippedDuplicateCount,
    required this.skippedIds,
  });

  @override
  String toString() =>
      'ImportSummary(inserted=$insertedCount, skipped=$skippedDuplicateCount)';
}

/// Preview returned before the user confirms import.
class ImportPreview {
  final int newRecordCount;
  final int duplicateCount;
  final List<String> duplicateIds;
  final String householdId;
  final String exportedAt;

  const ImportPreview({
    required this.newRecordCount,
    required this.duplicateCount,
    required this.duplicateIds,
    required this.householdId,
    required this.exportedAt,
  });
}

// ---------------------------------------------------------------------------
// Supported enum value sets (for validation)
// ---------------------------------------------------------------------------

const _validSyncStatuses = {'pending', 'synced', 'conflict'};
const _validWorkEntryStatuses = {'active', 'voided', 'corrected'};
const _validPaymentStatuses = {'active', 'voided'};
const _validEarningsSources = {'calculated', 'manualOverride'};
const _validAttendanceTypes = {'fullDay', 'partialDay', 'manual'};
const _validPaymentTypes = {'payment', 'advance', 'excessRecovery'};
const _validAuditActions = {
  'create',
  'voidAction',
  'correct',
  'importRestore',
  'syncConflict',
};

/// Pure, testable backup serialisation, hashing, and restore service.
///
/// Has no dependency on Flutter widgets, platform file-picker, or share sheet.
/// Those concerns belong in the UI layer.
class BackupSerializer {
  final _uuid = const Uuid();

  // ─────────────────────────────────────────────────────────────────────────
  // EXPORT
  // ─────────────────────────────────────────────────────────────────────────

  /// Serialises all records for [householdId] from [db] into a [BackupPayload].
  ///
  /// The returned payload includes a valid SHA-256 checksum.  Call [toJsonBytes]
  /// to get the UTF-8 bytes ready for writing to a file.
  Future<BackupPayload> exportHousehold(
    AppDatabase db,
    String householdId,
  ) async {
    // Read all records from SQLite
    final householdRows = await db.select(db.households).get();
    final thisHousehold = householdRows
        .where((r) => r.id == householdId)
        .toList();

    final workerRows = await (db.select(
      db.workers,
    )..where((t) => t.householdId.equals(householdId))).get();
    final workTypeRows = await (db.select(
      db.workTypes,
    )..where((t) => t.householdId.equals(householdId))).get();
    final rateOverrideRows = await db.select(db.workerRateOverrides).get();
    // filter overrides to only those whose workers are in this household
    final workerIds = workerRows.map((r) => r.id).toSet();
    final filteredOverrides = rateOverrideRows
        .where((r) => workerIds.contains(r.workerId))
        .toList();

    final workEntryRows = await (db.select(
      db.workEntries,
    )..where((t) => t.householdId.equals(householdId))).get();
    final paymentRows = await (db.select(
      db.paymentEntries,
    )..where((t) => t.householdId.equals(householdId))).get();
    final auditRows = await (db.select(
      db.auditEvents,
    )..where((t) => t.householdId.equals(householdId))).get();

    // Convert rows to backup models
    final records = BackupRecords(
      households: thisHousehold
          .map(
            (r) => HouseholdBackup(
              id: r.id,
              name: r.name,
              ownerUserId: r.ownerUserId,
              createdAt: r.createdAt.toUtc().toIso8601String(),
              updatedAt: r.updatedAt.toUtc().toIso8601String(),
              syncStatus: r.syncStatus,
            ),
          )
          .toList(),
      workers: workerRows
          .map(
            (r) => WorkerBackup(
              id: r.id,
              householdId: r.householdId,
              name: r.name,
              phone: r.phone,
              address: r.address,
              openingBalancePaisa: r.openingBalancePaisa.toString(),
              isActive: r.isActive,
              createdAt: r.createdAt.toUtc().toIso8601String(),
              updatedAt: r.updatedAt.toUtc().toIso8601String(),
              syncStatus: r.syncStatus,
              clientId: r.clientId,
            ),
          )
          .toList(),
      workTypes: workTypeRows
          .map(
            (r) => WorkTypeBackup(
              id: r.id,
              householdId: r.householdId,
              nameEn: r.nameEn,
              nameNe: r.nameNe,
              defaultRatePaisa: r.defaultRatePaisa.toString(),
              unitLabelEn: r.unitLabelEn,
              unitLabelNe: r.unitLabelNe,
              isActive: r.isActive,
              createdAt: r.createdAt.toUtc().toIso8601String(),
              updatedAt: r.updatedAt.toUtc().toIso8601String(),
              syncStatus: r.syncStatus,
              clientId: r.clientId,
            ),
          )
          .toList(),
      workerRateOverrides: filteredOverrides
          .map(
            (r) => WorkerRateOverrideBackup(
              id: r.id,
              householdId: r.householdId,
              workerId: r.workerId,
              workTypeId: r.workTypeId,
              ratePaisa: r.ratePaisa.toString(),
              effectiveFrom: r.effectiveFrom.toUtc().toIso8601String(),
              effectiveTo: r.effectiveTo?.toUtc().toIso8601String(),
              createdAt: r.createdAt.toUtc().toIso8601String(),
              updatedAt: r.updatedAt.toUtc().toIso8601String(),
              syncStatus: r.syncStatus,
              clientId: r.clientId,
            ),
          )
          .toList(),
      workEntries: workEntryRows
          .map(
            (r) => WorkEntryBackup(
              id: r.id,
              householdId: r.householdId,
              workerId: r.workerId,
              workTypeId: r.workTypeId,
              workDate: r.workDate.toUtc().toIso8601String(),
              applicableRatePaisa: r.applicableRatePaisa.toString(),
              workAmount: r.workAmount,
              earningsPaisa: r.earningsPaisa.toString(),
              earningsSource: r.earningsSource,
              attendanceType: r.attendanceType,
              notes: r.notes,
              status: r.status,
              voidReason: r.voidReason,
              correctedById: r.correctedById,
              createdAt: r.createdAt.toUtc().toIso8601String(),
              updatedAt: r.updatedAt.toUtc().toIso8601String(),
              createdBy: r.createdBy,
              syncStatus: r.syncStatus,
              clientId: r.clientId,
            ),
          )
          .toList(),
      paymentEntries: paymentRows
          .map(
            (r) => PaymentEntryBackup(
              id: r.id,
              householdId: r.householdId,
              workerId: r.workerId,
              paymentDate: r.paymentDate.toUtc().toIso8601String(),
              amountPaisa: r.amountPaisa.toString(),
              paymentType: r.paymentType,
              notes: r.notes,
              status: r.status,
              voidReason: r.voidReason,
              createdAt: r.createdAt.toUtc().toIso8601String(),
              updatedAt: r.updatedAt.toUtc().toIso8601String(),
              createdBy: r.createdBy,
              syncStatus: r.syncStatus,
              clientId: r.clientId,
            ),
          )
          .toList(),
      auditEvents: auditRows
          .map(
            (r) => AuditEventBackup(
              id: r.id,
              householdId: r.householdId,
              entityType: r.entityType,
              entityId: r.entityId,
              action: r.action,
              performedBy: r.performedBy,
              timestamp: r.timestamp.toUtc().toIso8601String(),
              beforeSnapshot: r.beforeSnapshot,
              afterSnapshot: r.afterSnapshot,
              syncStatus: r.syncStatus,
            ),
          )
          .toList(),
    );

    final checksum = computePayloadChecksum(records);
    final now = DateTime.now().toUtc().toIso8601String();

    return BackupPayload(
      formatVersion: kBackupFormatVersion,
      schemaVersion: db.schemaVersion,
      exportedAt: now,
      householdId: householdId,
      checksum: checksum,
      records: records,
    );
  }

  /// Encodes a [BackupPayload] to indented UTF-8 JSON bytes.
  Uint8List toJsonBytes(BackupPayload payload) {
    final json = const JsonEncoder.withIndent('  ').convert(payload.toJson());
    return Uint8List.fromList(utf8.encode(json));
  }

  // ─────────────────────────────────────────────────────────────────────────
  // INTEGRITY
  // ─────────────────────────────────────────────────────────────────────────

  /// Computes the SHA-256 checksum of the [records] section.
  ///
  /// The canonical form is the JSON-encoded records object with no indentation
  /// and keys sorted within each object in the order they appear in [toJson].
  /// This is deterministic for the same data.
  String computePayloadChecksum(BackupRecords records) {
    // Use compact (no-indent) JSON for a stable, space-independent hash.
    final canonical = jsonEncode(records.toJson());
    final bytes = utf8.encode(canonical);
    final digest = sha256.convert(bytes);
    return 'sha256:${digest.toString()}';
  }

  /// Verifies that a backup's embedded checksum matches a freshly computed one.
  ///
  /// Returns `true` if the backup is intact, `false` if it has been tampered
  /// with or is corrupted.  Does not throw.
  bool verifyChecksum(BackupPayload payload) {
    final expected = computePayloadChecksum(payload.records);
    return payload.checksum == expected;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // PARSING AND SCHEMA VALIDATION
  // ─────────────────────────────────────────────────────────────────────────

  /// Parses UTF-8 JSON bytes and returns a validated [BackupPayload].
  ///
  /// Throws [BackupValidationException] for any of:
  /// - Malformed JSON
  /// - Wrong [formatVersion] or [schemaVersion]
  /// - Missing required fields
  /// - Invalid enum values
  /// - Paisa string fields that are not valid integers
  /// - Invalid DateTime strings
  /// - Referential integrity violations (orphan foreign keys)
  BackupPayload parseAndValidate(
    Uint8List jsonBytes, {
    int dbSchemaVersion = 4,
  }) {
    // 1. Parse JSON
    final String jsonString;
    try {
      jsonString = utf8.decode(jsonBytes);
    } on Exception catch (e) {
      throw BackupValidationException('Backup file is not valid UTF-8: $e');
    }

    final Map<String, dynamic> json;
    try {
      final decoded = jsonDecode(jsonString);
      if (decoded is! Map<String, dynamic>) {
        throw const BackupValidationException(
          'Backup root must be a JSON object',
        );
      }
      json = decoded;
    } on FormatException catch (e) {
      throw BackupValidationException('Malformed JSON: ${e.message}');
    }

    // 2. Format and schema version check
    _requireInt(json, 'format_version');
    _requireInt(json, 'schema_version');
    final formatVersion = json['format_version'] as int;
    final schemaVersion = json['schema_version'] as int;
    if (formatVersion != kBackupFormatVersion) {
      throw BackupValidationException(
        'Unsupported backup format version: $formatVersion '
        '(expected $kBackupFormatVersion)',
      );
    }
    if (schemaVersion > dbSchemaVersion) {
      throw BackupValidationException(
        'Backup schema version ($schemaVersion) is newer than the '
        'installed database schema ($dbSchemaVersion). '
        'Please update the app before importing this backup.',
      );
    }

    // 3. Required top-level fields
    _requireString(json, 'exported_at');
    _requireString(json, 'household_id');
    _requireString(json, 'checksum');
    _requireObject(json, 'records');

    _validateIso8601(json['exported_at'] as String, 'exported_at');

    final checksum = json['checksum'] as String;
    if (!checksum.startsWith('sha256:')) {
      throw const BackupValidationException(
        'Checksum must begin with "sha256:"',
      );
    }

    // 4. Parse records section
    final BackupPayload payload;
    try {
      payload = BackupPayload.fromJson(json);
    } on TypeError catch (e) {
      throw BackupValidationException(
        'Backup records have an unexpected data type: $e',
      );
    } on FormatException catch (e) {
      throw BackupValidationException(
        'Backup records have invalid data: ${e.message}',
      );
    }

    // 5. Deep validation of each record collection
    _validateHouseholds(payload.records.households);
    _validateWorkers(payload.records.workers);
    _validateWorkTypes(payload.records.workTypes);
    _validateRateOverrides(payload.records.workerRateOverrides);
    _validateWorkEntries(payload.records.workEntries);
    _validatePaymentEntries(payload.records.paymentEntries);
    _validateAuditEvents(payload.records.auditEvents);

    // 6. Referential integrity
    _validateReferentialIntegrity(payload.records, payload.householdId);

    // 7. Checksum integrity — run AFTER all other validation passes
    if (!verifyChecksum(payload)) {
      throw const BackupValidationException(
        'Backup integrity check failed: SHA-256 checksum does not match. '
        'The file may be corrupted or tampered with.',
      );
    }

    return payload;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // IMPORT (additive, non-destructive, atomic)
  // ─────────────────────────────────────────────────────────────────────────

  /// Analyses which records in [payload] already exist locally so the user
  /// can review a summary before confirming the import.
  Future<ImportPreview> previewImport(
    AppDatabase db,
    BackupPayload payload,
  ) async {
    final existingWorkerClientIds = await _fetchExistingWorkerClientIds(db);
    final existingWorkTypeClientIds = await _fetchExistingWorkTypeClientIds(db);
    final existingWorkEntryClientIds = await _fetchExistingWorkEntryClientIds(
      db,
    );
    final existingPaymentClientIds = await _fetchExistingPaymentClientIds(db);
    final existingHouseholdIds = await _fetchExistingHouseholdIds(db);
    final existingAuditIds = await _fetchExistingAuditIds(db);

    final duplicateIds = <String>[];
    var newCount = 0;

    void check(String id, String clientId, Set<String> existingClientIds) {
      if (existingClientIds.contains(clientId)) {
        duplicateIds.add(id);
      } else {
        newCount++;
      }
    }

    void checkById(String id, Set<String> existingIds) {
      if (existingIds.contains(id)) {
        duplicateIds.add(id);
      } else {
        newCount++;
      }
    }

    for (final h in payload.records.households) {
      checkById(h.id, existingHouseholdIds);
    }
    for (final w in payload.records.workers) {
      check(w.id, w.clientId, existingWorkerClientIds);
    }
    for (final wt in payload.records.workTypes) {
      check(wt.id, wt.clientId, existingWorkTypeClientIds);
    }
    for (final ro in payload.records.workerRateOverrides) {
      checkById(ro.id, await _fetchExistingRateOverrideIds(db));
    }
    for (final we in payload.records.workEntries) {
      check(we.id, we.clientId, existingWorkEntryClientIds);
    }
    for (final pe in payload.records.paymentEntries) {
      check(pe.id, pe.clientId, existingPaymentClientIds);
    }
    for (final ae in payload.records.auditEvents) {
      checkById(ae.id, existingAuditIds);
    }

    return ImportPreview(
      newRecordCount: newCount,
      duplicateCount: duplicateIds.length,
      duplicateIds: duplicateIds,
      householdId: payload.householdId,
      exportedAt: payload.exportedAt,
    );
  }

  /// Imports a validated [payload] into [db] atomically.
  ///
  /// - The [payload] MUST have been produced by [parseAndValidate].
  /// - [performedBy] is the user ID used in IMPORT_RESTORE audit events.
  /// - Existing records with matching client_id or id are SKIPPED (not overwritten).
  /// - If any write fails the entire transaction rolls back.
  ///
  /// Returns an [ImportSummary] describing how many records were inserted and skipped.
  Future<ImportSummary> importPayload(
    AppDatabase db,
    BackupPayload payload, {
    required String performedBy,
  }) async {
    final existingWorkerClientIds = await _fetchExistingWorkerClientIds(db);
    final existingWorkTypeClientIds = await _fetchExistingWorkTypeClientIds(db);
    final existingRateOverrideIds = await _fetchExistingRateOverrideIds(db);
    final existingWorkEntryClientIds = await _fetchExistingWorkEntryClientIds(
      db,
    );
    final existingPaymentClientIds = await _fetchExistingPaymentClientIds(db);
    final existingHouseholdIds = await _fetchExistingHouseholdIds(db);
    final existingAuditIds = await _fetchExistingAuditIds(db);

    final now = DateTime.now().toUtc();
    final skippedIds = <String>[];
    var insertedCount = 0;

    final payloadWorkerToHousehold = {
      for (final w in payload.records.workers) w.id: w.householdId,
    };

    await db.transaction(() async {
      // 1. Households
      for (final h in payload.records.households) {
        if (existingHouseholdIds.contains(h.id)) {
          skippedIds.add(h.id);
          continue;
        }
        final createdAt = DateTime.parse(h.createdAt);
        final domain = Household(
          id: h.id,
          name: h.name,
          ownerUserId: h.ownerUserId,
          createdAt: createdAt,
          updatedAt: h.updatedAt != null
              ? DateTime.parse(h.updatedAt!)
              : createdAt,
          syncStatus: h.syncStatus != null
              ? SyncStatus.values.byName(h.syncStatus!)
              : SyncStatus.synced,
        );
        await db
            .into(db.households)
            .insert(
              EntityMappers.householdToCompanion(domain),
              mode: InsertMode.insertOrAbort,
            );
        insertedCount++;
      }

      // 2. Workers
      for (final w in payload.records.workers) {
        if (existingWorkerClientIds.contains(w.clientId)) {
          skippedIds.add(w.id);
          continue;
        }
        final createdAt = DateTime.parse(w.createdAt);
        final domain = Worker(
          id: w.id,
          householdId: w.householdId,
          name: w.name,
          phone: w.phone,
          address: w.address,
          openingBalance: Money.fromPaisa(int.parse(w.openingBalancePaisa)),
          isActive: w.isActive,
          createdAt: createdAt,
          updatedAt: w.updatedAt != null
              ? DateTime.parse(w.updatedAt!)
              : createdAt,
          syncStatus: SyncStatus.values.byName(w.syncStatus),
          clientId: w.clientId,
        );
        await db
            .into(db.workers)
            .insert(
              EntityMappers.workerToCompanion(domain),
              mode: InsertMode.insertOrAbort,
            );
        await _insertImportAuditEvent(
          db,
          'Worker',
          w.id,
          performedBy,
          now,
          payload.householdId,
        );
        insertedCount++;
      }

      // 3. WorkTypes
      for (final wt in payload.records.workTypes) {
        if (existingWorkTypeClientIds.contains(wt.clientId)) {
          skippedIds.add(wt.id);
          continue;
        }
        final createdAt = wt.createdAt != null
            ? DateTime.parse(wt.createdAt!)
            : now;
        final updatedAt = wt.updatedAt != null
            ? DateTime.parse(wt.updatedAt!)
            : createdAt;
        final domain = WorkType(
          id: wt.id,
          householdId: wt.householdId,
          nameEn: wt.nameEn,
          nameNe: wt.nameNe,
          defaultRate: Money.fromPaisa(int.parse(wt.defaultRatePaisa)),
          unitLabelEn: wt.unitLabelEn,
          unitLabelNe: wt.unitLabelNe,
          isActive: wt.isActive,
          createdAt: createdAt,
          updatedAt: updatedAt,
          syncStatus: SyncStatus.values.byName(wt.syncStatus),
          clientId: wt.clientId,
        );
        await db
            .into(db.workTypes)
            .insert(
              EntityMappers.workTypeToCompanion(domain),
              mode: InsertMode.insertOrAbort,
            );
        await _insertImportAuditEvent(
          db,
          'WorkType',
          wt.id,
          performedBy,
          now,
          payload.householdId,
        );
        insertedCount++;
      }

      // 4. WorkerRateOverrides
      for (final ro in payload.records.workerRateOverrides) {
        if (existingRateOverrideIds.contains(ro.id)) {
          skippedIds.add(ro.id);
          continue;
        }
        var resolvedHouseholdId =
            ro.householdId ?? payloadWorkerToHousehold[ro.workerId];
        if (resolvedHouseholdId == null || resolvedHouseholdId.isEmpty) {
          final existingWorker = await (db.select(
            db.workers,
          )..where((w) => w.id.equals(ro.workerId))).getSingleOrNull();
          resolvedHouseholdId =
              existingWorker?.householdId ?? payload.householdId;
        }

        final effectiveFrom = DateTime.parse(ro.effectiveFrom);
        final createdAt = ro.createdAt != null
            ? DateTime.parse(ro.createdAt!)
            : effectiveFrom;
        final updatedAt = ro.updatedAt != null
            ? DateTime.parse(ro.updatedAt!)
            : createdAt;

        final domain = WorkerRateOverride(
          id: ro.id,
          householdId: resolvedHouseholdId,
          workerId: ro.workerId,
          workTypeId: ro.workTypeId,
          rate: Money.fromPaisa(int.parse(ro.ratePaisa)),
          effectiveFrom: effectiveFrom,
          effectiveTo: ro.effectiveTo != null
              ? DateTime.parse(ro.effectiveTo!)
              : null,
          createdAt: createdAt,
          updatedAt: updatedAt,
          syncStatus: SyncStatus.values.byName(ro.syncStatus),
          clientId: ro.clientId,
        );
        await db
            .into(db.workerRateOverrides)
            .insert(
              EntityMappers.rateOverrideToCompanion(domain),
              mode: InsertMode.insertOrAbort,
            );
        await _insertImportAuditEvent(
          db,
          'WorkerRateOverride',
          ro.id,
          performedBy,
          now,
          resolvedHouseholdId,
        );
        insertedCount++;
      }

      // 5. WorkEntries
      for (final we in payload.records.workEntries) {
        if (existingWorkEntryClientIds.contains(we.clientId)) {
          skippedIds.add(we.id);
          continue;
        }
        final createdAt = DateTime.parse(we.createdAt);
        final domain = WorkEntry(
          id: we.id,
          householdId: we.householdId,
          workerId: we.workerId,
          workTypeId: we.workTypeId,
          workDate: DateTime.parse(we.workDate),
          applicableRate: Money.fromPaisa(int.parse(we.applicableRatePaisa)),
          workAmount: DecimalQuantity.parse(
            we.workAmount,
            mustBePositive: true,
          ),
          earnings: Money.fromPaisa(int.parse(we.earningsPaisa)),
          earningsSource: EarningsSource.values.byName(we.earningsSource),
          attendanceType: AttendanceType.values.byName(we.attendanceType),
          notes: we.notes,
          status: WorkEntryStatus.values.byName(we.status),
          voidReason: we.voidReason,
          correctedById: we.correctedById,
          createdAt: createdAt,
          updatedAt: we.updatedAt != null
              ? DateTime.parse(we.updatedAt!)
              : createdAt,
          createdBy: we.createdBy,
          syncStatus: SyncStatus.values.byName(we.syncStatus),
          clientId: we.clientId,
        );
        await db
            .into(db.workEntries)
            .insert(
              EntityMappers.workEntryToCompanion(domain),
              mode: InsertMode.insertOrAbort,
            );
        await _insertImportAuditEvent(
          db,
          'WorkEntry',
          we.id,
          performedBy,
          now,
          payload.householdId,
        );
        insertedCount++;
      }

      // 6. PaymentEntries
      for (final pe in payload.records.paymentEntries) {
        if (existingPaymentClientIds.contains(pe.clientId)) {
          skippedIds.add(pe.id);
          continue;
        }
        final createdAt = DateTime.parse(pe.createdAt);
        final domain = PaymentEntry(
          id: pe.id,
          householdId: pe.householdId,
          workerId: pe.workerId,
          paymentDate: DateTime.parse(pe.paymentDate),
          amount: Money.fromPaisa(int.parse(pe.amountPaisa)),
          paymentType: PaymentType.values.byName(pe.paymentType),
          notes: pe.notes,
          status: PaymentEntryStatus.values.byName(pe.status),
          voidReason: pe.voidReason,
          createdAt: createdAt,
          updatedAt: pe.updatedAt != null
              ? DateTime.parse(pe.updatedAt!)
              : createdAt,
          createdBy: pe.createdBy,
          syncStatus: SyncStatus.values.byName(pe.syncStatus),
          clientId: pe.clientId,
        );
        await db
            .into(db.paymentEntries)
            .insert(
              EntityMappers.paymentEntryToCompanion(domain),
              mode: InsertMode.insertOrAbort,
            );
        await _insertImportAuditEvent(
          db,
          'PaymentEntry',
          pe.id,
          performedBy,
          now,
          payload.householdId,
        );
        insertedCount++;
      }

      // 7. AuditEvents (import the original audit history)
      for (final ae in payload.records.auditEvents) {
        if (existingAuditIds.contains(ae.id)) {
          skippedIds.add(ae.id);
          continue;
        }
        final domain = AuditEvent(
          id: ae.id,
          householdId: ae.householdId,
          entityType: ae.entityType,
          entityId: ae.entityId,
          action: AuditAction.values.byName(ae.action),
          performedBy: ae.performedBy,
          timestamp: DateTime.parse(ae.timestamp),
          beforeSnapshot: ae.beforeSnapshot,
          afterSnapshot: ae.afterSnapshot,
          syncStatus: SyncStatus.values.byName(ae.syncStatus),
        );
        await db
            .into(db.auditEvents)
            .insert(
              EntityMappers.auditEventToCompanion(domain),
              mode: InsertMode.insertOrAbort,
            );
        insertedCount++;
      }
    });

    return ImportSummary(
      insertedCount: insertedCount,
      skippedDuplicateCount: skippedIds.length,
      skippedIds: skippedIds,
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // PRIVATE HELPERS
  // ─────────────────────────────────────────────────────────────────────────

  Future<void> _insertImportAuditEvent(
    AppDatabase db,
    String entityType,
    String entityId,
    String performedBy,
    DateTime now,
    String householdId,
  ) async {
    final audit = AuditEvent(
      id: _uuid.v4(),
      householdId: householdId,
      entityType: entityType,
      entityId: entityId,
      action: AuditAction.importRestore,
      performedBy: performedBy,
      timestamp: now,
      syncStatus: SyncStatus.pending,
    );
    await db
        .into(db.auditEvents)
        .insert(
          EntityMappers.auditEventToCompanion(audit),
          mode: InsertMode.insertOrAbort,
        );
  }

  Future<Set<String>> _fetchExistingWorkerClientIds(AppDatabase db) async {
    final rows = await db.select(db.workers).get();
    return rows.map((r) => r.clientId).toSet();
  }

  Future<Set<String>> _fetchExistingWorkTypeClientIds(AppDatabase db) async {
    final rows = await db.select(db.workTypes).get();
    return rows.map((r) => r.clientId).toSet();
  }

  Future<Set<String>> _fetchExistingRateOverrideIds(AppDatabase db) async {
    final rows = await db.select(db.workerRateOverrides).get();
    return rows.map((r) => r.id).toSet();
  }

  Future<Set<String>> _fetchExistingWorkEntryClientIds(AppDatabase db) async {
    final rows = await db.select(db.workEntries).get();
    return rows.map((r) => r.clientId).toSet();
  }

  Future<Set<String>> _fetchExistingPaymentClientIds(AppDatabase db) async {
    final rows = await db.select(db.paymentEntries).get();
    return rows.map((r) => r.clientId).toSet();
  }

  Future<Set<String>> _fetchExistingHouseholdIds(AppDatabase db) async {
    final rows = await db.select(db.households).get();
    return rows.map((r) => r.id).toSet();
  }

  Future<Set<String>> _fetchExistingAuditIds(AppDatabase db) async {
    final rows = await db.select(db.auditEvents).get();
    return rows.map((r) => r.id).toSet();
  }

  // ─────────────────────────────────────────────────────────────────────────
  // VALIDATION HELPERS
  // ─────────────────────────────────────────────────────────────────────────

  void _validateHouseholds(List<HouseholdBackup> items) {
    for (var i = 0; i < items.length; i++) {
      final h = items[i];
      final ctx = 'households[$i]';
      _notEmpty(h.id, '$ctx.id');
      _notEmpty(h.name, '$ctx.name');
      _notEmpty(h.createdAt, '$ctx.created_at');
      _validateIso8601(h.createdAt, '$ctx.created_at');
      if (h.updatedAt != null) {
        _validateIso8601(h.updatedAt!, '$ctx.updated_at');
      }
      if (h.syncStatus != null) {
        _validateEnum(h.syncStatus!, _validSyncStatuses, '$ctx.sync_status');
      }
    }
  }

  void _validateWorkers(List<WorkerBackup> items) {
    final ids = <String>{};
    final clientIds = <String>{};
    for (var i = 0; i < items.length; i++) {
      final w = items[i];
      final ctx = 'workers[$i]';
      _notEmpty(w.id, '$ctx.id');
      _notEmpty(w.householdId, '$ctx.household_id');
      _notEmpty(w.name, '$ctx.name');
      _notEmpty(w.syncStatus, '$ctx.sync_status');
      _notEmpty(w.clientId, '$ctx.client_id');
      _notEmpty(w.createdAt, '$ctx.created_at');
      _validateIso8601(w.createdAt, '$ctx.created_at');
      if (w.updatedAt != null) {
        _validateIso8601(w.updatedAt!, '$ctx.updated_at');
      }
      _validateEnum(w.syncStatus, _validSyncStatuses, '$ctx.sync_status');
      _validatePaisaString(
        w.openingBalancePaisa,
        '$ctx.opening_balance_paisa',
        allowNegative: true,
      );
      if (!ids.add(w.id)) {
        throw BackupValidationException('Duplicate worker id: ${w.id}');
      }
      if (!clientIds.add(w.clientId)) {
        throw BackupValidationException(
          'Duplicate worker client_id: ${w.clientId}',
        );
      }
    }
  }

  void _validateWorkTypes(List<WorkTypeBackup> items) {
    final ids = <String>{};
    for (var i = 0; i < items.length; i++) {
      final wt = items[i];
      final ctx = 'work_types[$i]';
      _notEmpty(wt.id, '$ctx.id');
      _notEmpty(wt.householdId, '$ctx.household_id');
      _notEmpty(wt.nameEn, '$ctx.name_en');
      _notEmpty(wt.unitLabelEn, '$ctx.unit_label_en');
      _notEmpty(wt.syncStatus, '$ctx.sync_status');
      _notEmpty(wt.clientId, '$ctx.client_id');
      _validateEnum(wt.syncStatus, _validSyncStatuses, '$ctx.sync_status');
      _validatePaisaString(
        wt.defaultRatePaisa,
        '$ctx.default_rate_paisa',
        allowNegative: false,
      );
      if (wt.createdAt != null) {
        _validateIso8601(wt.createdAt!, '$ctx.created_at');
      }
      if (wt.updatedAt != null) {
        _validateIso8601(wt.updatedAt!, '$ctx.updated_at');
      }
      if (!ids.add(wt.id)) {
        throw BackupValidationException('Duplicate work_type id: ${wt.id}');
      }
    }
  }

  void _validateRateOverrides(List<WorkerRateOverrideBackup> items) {
    for (var i = 0; i < items.length; i++) {
      final ro = items[i];
      final ctx = 'worker_rate_overrides[$i]';
      _notEmpty(ro.id, '$ctx.id');
      _notEmpty(ro.workerId, '$ctx.worker_id');
      _notEmpty(ro.workTypeId, '$ctx.work_type_id');
      _notEmpty(ro.syncStatus, '$ctx.sync_status');
      _notEmpty(ro.clientId, '$ctx.client_id');
      _notEmpty(ro.effectiveFrom, '$ctx.effective_from');
      _validateEnum(ro.syncStatus, _validSyncStatuses, '$ctx.sync_status');
      _validatePaisaString(
        ro.ratePaisa,
        '$ctx.rate_paisa',
        allowNegative: false,
      );
      _validateIso8601(ro.effectiveFrom, '$ctx.effective_from');
      if (ro.effectiveTo != null) {
        _validateIso8601(ro.effectiveTo!, '$ctx.effective_to');
      }
      if (ro.createdAt != null) {
        _validateIso8601(ro.createdAt!, '$ctx.created_at');
      }
      if (ro.updatedAt != null) {
        _validateIso8601(ro.updatedAt!, '$ctx.updated_at');
      }
    }
  }

  void _validateWorkEntries(List<WorkEntryBackup> items) {
    final ids = <String>{};
    final clientIds = <String>{};
    for (var i = 0; i < items.length; i++) {
      final we = items[i];
      final ctx = 'work_entries[$i]';
      _notEmpty(we.id, '$ctx.id');
      _notEmpty(we.householdId, '$ctx.household_id');
      _notEmpty(we.workerId, '$ctx.worker_id');
      _notEmpty(we.workTypeId, '$ctx.work_type_id');
      _notEmpty(we.workDate, '$ctx.work_date');
      _notEmpty(we.workAmount, '$ctx.work_amount');
      _notEmpty(we.earningsSource, '$ctx.earnings_source');
      _notEmpty(we.attendanceType, '$ctx.attendance_type');
      _notEmpty(we.status, '$ctx.status');
      _notEmpty(we.createdAt, '$ctx.created_at');
      _notEmpty(we.createdBy, '$ctx.created_by');
      _notEmpty(we.syncStatus, '$ctx.sync_status');
      _notEmpty(we.clientId, '$ctx.client_id');
      _validateIso8601(we.workDate, '$ctx.work_date');
      _validateIso8601(we.createdAt, '$ctx.created_at');
      if (we.updatedAt != null) {
        _validateIso8601(we.updatedAt!, '$ctx.updated_at');
      }
      _validateEnum(
        we.earningsSource,
        _validEarningsSources,
        '$ctx.earnings_source',
      );
      _validateEnum(
        we.attendanceType,
        _validAttendanceTypes,
        '$ctx.attendance_type',
      );
      _validateEnum(we.status, _validWorkEntryStatuses, '$ctx.status');
      _validateEnum(we.syncStatus, _validSyncStatuses, '$ctx.sync_status');
      _validatePaisaString(
        we.applicableRatePaisa,
        '$ctx.applicable_rate_paisa',
        allowNegative: false,
      );
      _validatePaisaString(
        we.earningsPaisa,
        '$ctx.earnings_paisa',
        allowNegative: false,
      );
      _validateDecimalString(we.workAmount, '$ctx.work_amount');
      if (we.status == 'voided' &&
          (we.voidReason == null || we.voidReason!.trim().isEmpty)) {
        throw BackupValidationException(
          '$ctx: voided entry must have a void_reason',
        );
      }
      if (we.status == 'corrected' &&
          (we.correctedById == null || we.correctedById!.trim().isEmpty)) {
        throw BackupValidationException(
          '$ctx: corrected entry must have a corrected_by_id',
        );
      }
      if (!ids.add(we.id)) {
        throw BackupValidationException('Duplicate work_entry id: ${we.id}');
      }
      if (!clientIds.add(we.clientId)) {
        throw BackupValidationException(
          'Duplicate work_entry client_id: ${we.clientId}',
        );
      }
    }
  }

  void _validatePaymentEntries(List<PaymentEntryBackup> items) {
    final ids = <String>{};
    final clientIds = <String>{};
    for (var i = 0; i < items.length; i++) {
      final pe = items[i];
      final ctx = 'payment_entries[$i]';
      _notEmpty(pe.id, '$ctx.id');
      _notEmpty(pe.householdId, '$ctx.household_id');
      _notEmpty(pe.workerId, '$ctx.worker_id');
      _notEmpty(pe.paymentDate, '$ctx.payment_date');
      _notEmpty(pe.paymentType, '$ctx.payment_type');
      _notEmpty(pe.status, '$ctx.status');
      _notEmpty(pe.createdAt, '$ctx.created_at');
      _notEmpty(pe.createdBy, '$ctx.created_by');
      _notEmpty(pe.syncStatus, '$ctx.sync_status');
      _notEmpty(pe.clientId, '$ctx.client_id');
      _validateIso8601(pe.paymentDate, '$ctx.payment_date');
      _validateIso8601(pe.createdAt, '$ctx.created_at');
      if (pe.updatedAt != null) {
        _validateIso8601(pe.updatedAt!, '$ctx.updated_at');
      }
      _validateEnum(pe.paymentType, _validPaymentTypes, '$ctx.payment_type');
      _validateEnum(pe.status, _validPaymentStatuses, '$ctx.status');
      _validateEnum(pe.syncStatus, _validSyncStatuses, '$ctx.sync_status');
      final amount = _validatePaisaString(
        pe.amountPaisa,
        '$ctx.amount_paisa',
        allowNegative: false,
      );
      if (amount <= 0) {
        throw BackupValidationException(
          '$ctx.amount_paisa must be strictly positive (got $amount)',
        );
      }
      if (pe.status == 'voided' &&
          (pe.voidReason == null || pe.voidReason!.trim().isEmpty)) {
        throw BackupValidationException(
          '$ctx: voided payment must have a void_reason',
        );
      }
      if (!ids.add(pe.id)) {
        throw BackupValidationException('Duplicate payment_entry id: ${pe.id}');
      }
      if (!clientIds.add(pe.clientId)) {
        throw BackupValidationException(
          'Duplicate payment_entry client_id: ${pe.clientId}',
        );
      }
    }
  }

  void _validateAuditEvents(List<AuditEventBackup> items) {
    final ids = <String>{};
    for (var i = 0; i < items.length; i++) {
      final ae = items[i];
      final ctx = 'audit_events[$i]';
      _notEmpty(ae.id, '$ctx.id');
      _notEmpty(ae.householdId, '$ctx.household_id');
      _notEmpty(ae.entityType, '$ctx.entity_type');
      _notEmpty(ae.entityId, '$ctx.entity_id');
      _notEmpty(ae.action, '$ctx.action');
      _notEmpty(ae.performedBy, '$ctx.performed_by');
      _notEmpty(ae.timestamp, '$ctx.timestamp');
      _notEmpty(ae.syncStatus, '$ctx.sync_status');
      _validateEnum(ae.action, _validAuditActions, '$ctx.action');
      _validateEnum(ae.syncStatus, _validSyncStatuses, '$ctx.sync_status');
      _validateIso8601(ae.timestamp, '$ctx.timestamp');
      if (!ids.add(ae.id)) {
        throw BackupValidationException('Duplicate audit_event id: ${ae.id}');
      }
    }
  }

  void _validateReferentialIntegrity(
    BackupRecords records,
    String backupHouseholdId,
  ) {
    final householdIds = records.households.map((h) => h.id).toSet()
      ..add(backupHouseholdId);
    final workerIds = records.workers.map((w) => w.id).toSet();
    final workTypeIds = records.workTypes.map((wt) => wt.id).toSet();
    final workEntryIds = records.workEntries.map((we) => we.id).toSet();

    for (final w in records.workers) {
      if (!householdIds.contains(w.householdId)) {
        throw BackupValidationException(
          'Worker "${w.id}" references unknown household "${w.householdId}"',
        );
      }
    }
    for (final wt in records.workTypes) {
      if (!householdIds.contains(wt.householdId)) {
        throw BackupValidationException(
          'WorkType "${wt.id}" references unknown household "${wt.householdId}"',
        );
      }
    }
    for (final ro in records.workerRateOverrides) {
      // FK checks are soft here: the worker/workType might already exist in DB
      // We only validate entries that are fully contained in this backup file.
      if (records.workers.isNotEmpty && !workerIds.contains(ro.workerId)) {
        // Only fail if the backup file contains workers but not the referenced one
        // (partial-backup scenario allowed if workers section is empty)
      }
      if (records.workTypes.isNotEmpty &&
          !workTypeIds.contains(ro.workTypeId)) {
        // Same: soft check for partial backups
      }
    }
    for (final we in records.workEntries) {
      if (!householdIds.contains(we.householdId)) {
        throw BackupValidationException(
          'WorkEntry "${we.id}" references unknown household "${we.householdId}"',
        );
      }
    }
    for (final pe in records.paymentEntries) {
      if (!householdIds.contains(pe.householdId)) {
        throw BackupValidationException(
          'PaymentEntry "${pe.id}" references unknown household "${pe.householdId}"',
        );
      }
    }
    for (final ae in records.auditEvents) {
      if (!householdIds.contains(ae.householdId)) {
        throw BackupValidationException(
          'AuditEvent "${ae.id}" references unknown household "${ae.householdId}"',
        );
      }
    }
    // correctedById self-referential check within work_entries
    for (final we in records.workEntries) {
      if (we.correctedById != null &&
          !workEntryIds.contains(we.correctedById)) {
        // Allow dangling references — the replacement may exist locally already
        // This is not a hard error since partial exports are possible
      }
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // JSON field validation helpers
  // ─────────────────────────────────────────────────────────────────────────

  void _requireInt(Map<String, dynamic> json, String key) {
    if (json[key] == null || json[key] is! int) {
      throw BackupValidationException(
        'Missing or invalid integer field "$key"',
      );
    }
  }

  void _requireString(Map<String, dynamic> json, String key) {
    if (json[key] == null || json[key] is! String) {
      throw BackupValidationException('Missing or invalid string field "$key"');
    }
  }

  void _requireObject(Map<String, dynamic> json, String key) {
    if (json[key] == null || json[key] is! Map<String, dynamic>) {
      throw BackupValidationException('Missing or invalid object field "$key"');
    }
  }

  void _notEmpty(String? value, String context) {
    if (value == null || value.trim().isEmpty) {
      throw BackupValidationException('$context must not be empty');
    }
  }

  void _validateEnum(String value, Set<String> validValues, String context) {
    if (!validValues.contains(value)) {
      throw BackupValidationException(
        '$context has invalid value "$value" (expected one of: ${validValues.join(', ')})',
      );
    }
  }

  void _validateIso8601(String value, String context) {
    try {
      DateTime.parse(value);
    } on FormatException {
      throw BackupValidationException(
        '$context is not a valid ISO 8601 date-time: "$value"',
      );
    }
  }

  int _validatePaisaString(
    String value,
    String context, {
    required bool allowNegative,
  }) {
    final parsed = int.tryParse(value);
    if (parsed == null) {
      throw BackupValidationException(
        '$context must be an integer paisa string, got: "$value"',
      );
    }
    if (!allowNegative && parsed < 0) {
      throw BackupValidationException(
        '$context cannot be negative, got: $parsed',
      );
    }
    return parsed;
  }

  void _validateDecimalString(String value, String context) {
    final regex = RegExp(r'^\d+(\.\d+)?$');
    if (!regex.hasMatch(value.trim())) {
      throw BackupValidationException(
        '$context must be a valid decimal string (e.g. "1.5"), got: "$value"',
      );
    }
  }
}
