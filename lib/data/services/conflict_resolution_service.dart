import 'dart:convert';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/sync_dao.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';

enum ConflictEntityType { workEntry, paymentEntry, worker, workType }

enum ConflictResolutionChoice { keepLocal, applyRemote }

/// Unified presentation model for a conflicted record.
class ConflictItem {
  final String id;
  final String clientId;
  final String householdId;
  final ConflictEntityType entityType;
  final String title;
  final String localSummary;
  final String remoteSummary;
  final Map<String, dynamic> localData;
  final Map<String, dynamic> remoteData;
  final dynamic localEntity;

  const ConflictItem({
    required this.id,
    required this.clientId,
    required this.householdId,
    required this.entityType,
    required this.title,
    required this.localSummary,
    required this.remoteSummary,
    required this.localData,
    required this.remoteData,
    this.localEntity,
  });
}

/// Service that coordinates manual conflict resolution workflows.
///
/// INVARIANTS:
/// - Never auto-resolves conflicts.
/// - Preserves immutable financial fields (earnings, rates, amounts).
/// - Records an audited correction event for every resolution.
/// - Transitions resolved records to 'pending' to propagate across devices.
class ConflictResolutionService {
  final SyncDao syncDao;

  const ConflictResolutionService({required this.syncDao});

  /// Gathers all conflicted items across all entity tables for the household.
  Future<List<ConflictItem>> getPendingConflicts(String householdId) async {
    final List<ConflictItem> items = [];

    // 1. WorkEntries
    final workEntries = await syncDao.getConflictedWorkEntries(householdId);
    for (final we in workEntries) {
      final audit = await syncDao.getLatestConflictAudit(householdId, we.id);
      Map<String, dynamic> remoteData = {};
      if (audit?.afterSnapshot != null) {
        try {
          remoteData =
              jsonDecode(audit!.afterSnapshot!) as Map<String, dynamic>;
        } catch (_) {}
      }

      final localStatus = we.status.name;
      final remoteStatus = remoteData['status']?.toString() ?? 'ACTIVE';

      items.add(
        ConflictItem(
          id: we.id,
          clientId: we.clientId,
          householdId: householdId,
          entityType: ConflictEntityType.workEntry,
          title:
              'Work Record (${we.id.length > 8 ? we.id.substring(0, 8) : we.id})',
          localSummary:
              'Status: $localStatus${we.voidReason != null ? " (${we.voidReason})" : ""}',
          remoteSummary:
              'Status: $remoteStatus${remoteData["voidReason"] != null ? " (${remoteData["voidReason"]})" : ""}',
          localData: {'status': localStatus, 'voidReason': we.voidReason},
          remoteData: remoteData,
          localEntity: we,
        ),
      );
    }

    // 2. PaymentEntries
    final paymentEntries = await syncDao.getConflictedPaymentEntries(
      householdId,
    );
    for (final pe in paymentEntries) {
      final audit = await syncDao.getLatestConflictAudit(householdId, pe.id);
      Map<String, dynamic> remoteData = {};
      if (audit?.afterSnapshot != null) {
        try {
          remoteData =
              jsonDecode(audit!.afterSnapshot!) as Map<String, dynamic>;
        } catch (_) {}
      }

      final localStatus = pe.status.name;
      final remoteStatus = remoteData['status']?.toString() ?? 'ACTIVE';

      items.add(
        ConflictItem(
          id: pe.id,
          clientId: pe.clientId,
          householdId: householdId,
          entityType: ConflictEntityType.paymentEntry,
          title: 'Payment Record (रू ${pe.amount.inRupees})',
          localSummary:
              'Status: $localStatus${pe.voidReason != null ? " (${pe.voidReason})" : ""}',
          remoteSummary:
              'Status: $remoteStatus${remoteData["voidReason"] != null ? " (${remoteData["voidReason"]})" : ""}',
          localData: {'status': localStatus, 'voidReason': pe.voidReason},
          remoteData: remoteData,
          localEntity: pe,
        ),
      );
    }

    // 3. Workers
    final workers = await syncDao.getConflictedWorkers(householdId);
    for (final w in workers) {
      final audit = await syncDao.getLatestConflictAudit(householdId, w.id);
      Map<String, dynamic> remoteData = {};
      if (audit?.afterSnapshot != null) {
        try {
          remoteData =
              jsonDecode(audit!.afterSnapshot!) as Map<String, dynamic>;
        } catch (_) {}
      }

      items.add(
        ConflictItem(
          id: w.id,
          clientId: w.clientId,
          householdId: householdId,
          entityType: ConflictEntityType.worker,
          title: 'Worker: ${w.name}',
          localSummary: 'Name: ${w.name}, Phone: ${w.phone ?? "None"}',
          remoteSummary:
              'Name: ${remoteData["name"] ?? w.name}, Phone: ${remoteData["phone"] ?? "None"}',
          localData: {'name': w.name, 'phone': w.phone},
          remoteData: remoteData,
          localEntity: w,
        ),
      );
    }

    // 4. WorkTypes
    final workTypes = await syncDao.getConflictedWorkTypes(householdId);
    for (final wt in workTypes) {
      final audit = await syncDao.getLatestConflictAudit(householdId, wt.id);
      Map<String, dynamic> remoteData = {};
      if (audit?.afterSnapshot != null) {
        try {
          remoteData =
              jsonDecode(audit!.afterSnapshot!) as Map<String, dynamic>;
        } catch (_) {}
      }

      items.add(
        ConflictItem(
          id: wt.id,
          clientId: wt.clientId,
          householdId: householdId,
          entityType: ConflictEntityType.workType,
          title: 'Work Type: ${wt.nameEn}',
          localSummary: 'Rate: रू ${wt.defaultRate.inRupees}',
          remoteSummary:
              'Rate: रू ${(remoteData["defaultRatePaisa"] != null) ? (remoteData["defaultRatePaisa"] as num) ~/ 100 : wt.defaultRate.inRupees}',
          localData: {
            'nameEn': wt.nameEn,
            'defaultRatePaisa': wt.defaultRate.inPaisa,
          },
          remoteData: remoteData,
          localEntity: wt,
        ),
      );
    }

    return items;
  }

  /// Resolves a single conflict with an explicit choice (keep local vs apply remote).
  Future<void> resolveConflict({
    required ConflictItem item,
    required ConflictResolutionChoice choice,
    required String resolvedBy,
  }) async {
    final keepLocal = choice == ConflictResolutionChoice.keepLocal;

    switch (item.entityType) {
      case ConflictEntityType.workEntry:
        WorkEntry? remote;
        if (!keepLocal && item.localEntity is WorkEntry) {
          final local = item.localEntity as WorkEntry;
          final statusStr = item.remoteData['status']?.toString();
          final status = statusStr != null
              ? WorkEntryStatus.values.byName(statusStr)
              : local.status;
          remote = local.copyWith(
            status: status,
            voidReason: item.remoteData['voidReason']?.toString(),
            notes: item.remoteData['notes']?.toString() ?? local.notes,
          );
        }
        await syncDao.resolveWorkEntryConflict(
          householdId: item.householdId,
          clientId: item.clientId,
          keepLocal: keepLocal,
          remoteVersion: remote,
          resolvedBy: resolvedBy,
        );
        break;

      case ConflictEntityType.paymentEntry:
        PaymentEntry? remote;
        if (!keepLocal && item.localEntity is PaymentEntry) {
          final local = item.localEntity as PaymentEntry;
          final statusStr = item.remoteData['status']?.toString();
          final status = statusStr != null
              ? PaymentEntryStatus.values.byName(statusStr)
              : local.status;
          remote = local.copyWith(
            status: status,
            voidReason: item.remoteData['voidReason']?.toString(),
            notes: item.remoteData['notes']?.toString() ?? local.notes,
          );
        }
        await syncDao.resolvePaymentEntryConflict(
          householdId: item.householdId,
          clientId: item.clientId,
          keepLocal: keepLocal,
          remoteVersion: remote,
          resolvedBy: resolvedBy,
        );
        break;

      case ConflictEntityType.worker:
        Worker? remote;
        if (!keepLocal && item.localEntity is Worker) {
          final local = item.localEntity as Worker;
          remote = local.copyWith(
            name: item.remoteData['name']?.toString() ?? local.name,
            phone: item.remoteData['phone']?.toString() ?? local.phone,
          );
        }
        await syncDao.resolveWorkerConflict(
          householdId: item.householdId,
          clientId: item.clientId,
          keepLocal: keepLocal,
          remoteVersion: remote,
          resolvedBy: resolvedBy,
        );
        break;

      case ConflictEntityType.workType:
        WorkType? remote;
        if (!keepLocal && item.localEntity is WorkType) {
          final local = item.localEntity as WorkType;
          final ratePaisa = item.remoteData['defaultRatePaisa'] as int?;
          remote = local.copyWith(
            nameEn: item.remoteData['nameEn']?.toString() ?? local.nameEn,
            defaultRate: ratePaisa != null
                ? Money.fromPaisa(ratePaisa)
                : local.defaultRate,
          );
        }
        await syncDao.resolveWorkTypeConflict(
          householdId: item.householdId,
          clientId: item.clientId,
          keepLocal: keepLocal,
          remoteVersion: remote,
          resolvedBy: resolvedBy,
        );
        break;
    }
  }
}
