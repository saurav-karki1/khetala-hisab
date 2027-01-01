import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/payment_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/worker_dao.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker_balance.dart';
import 'package:digital_khetala_hisab_kitab/domain/usecases/calculate_worker_balance.dart';

/// Calculates exact historical running balances for a combined set of work and payment entries.
///
/// Returns a map of `entryId` (workEntry.id or paymentEntry.id) -> `Money runningBalance`.
Map<String, Money> calculateLedgerRunningBalances({
  required Money openingBalance,
  required List<WorkEntry> workEntries,
  required List<PaymentEntry> paymentEntries,
}) {
  final List<
    ({
      DateTime date,
      DateTime createdAt,
      String id,
      int deltaPaisa,
      bool isActive,
    })
  >
  rawItems = [
    ...workEntries.map(
      (w) => (
        date: w.workDate,
        createdAt: w.createdAt,
        id: w.id,
        deltaPaisa: w.earnings.inPaisa,
        isActive: w.status == WorkEntryStatus.active,
      ),
    ),
    ...paymentEntries.map(
      (p) => (
        date: p.paymentDate,
        createdAt: p.createdAt,
        id: p.id,
        deltaPaisa: -p.amount.inPaisa,
        isActive: p.status == PaymentEntryStatus.active,
      ),
    ),
  ];

  // Stable chronological sort from oldest to newest:
  // 1. Transaction Date (AD) ascending
  // 2. CreatedAt timestamp ascending
  // 3. Work entries (positive delta) before payments (negative delta) if on exact same date/time
  rawItems.sort((a, b) {
    final dateCmp = a.date.compareTo(b.date);
    if (dateCmp != 0) return dateCmp;
    final createdCmp = a.createdAt.compareTo(b.createdAt);
    if (createdCmp != 0) return createdCmp;
    if (a.deltaPaisa > 0 && b.deltaPaisa < 0) return -1;
    if (a.deltaPaisa < 0 && b.deltaPaisa > 0) return 1;
    return a.id.compareTo(b.id);
  });

  final Map<String, Money> runningBalances = {};
  int currentPaisa = openingBalance.inPaisa;

  for (final item in rawItems) {
    if (item.isActive) {
      currentPaisa += item.deltaPaisa;
    }
    runningBalances[item.id] = Money.fromPaisa(currentPaisa);
  }

  return runningBalances;
}

/// Unified transaction item for chronological worker statement history.
sealed class LedgerTransactionItem {
  final DateTime date;
  final String id;
  final Money runningBalance;

  const LedgerTransactionItem({
    required this.date,
    required this.id,
    this.runningBalance = Money.zero,
  });
}

class WorkLedgerItem extends LedgerTransactionItem {
  final WorkEntry workEntry;

  WorkLedgerItem(this.workEntry, {super.runningBalance})
    : super(date: workEntry.workDate, id: workEntry.id);
}

class PaymentLedgerItem extends LedgerTransactionItem {
  final PaymentEntry paymentEntry;

  PaymentLedgerItem(this.paymentEntry, {super.runningBalance})
    : super(date: paymentEntry.paymentDate, id: paymentEntry.id);
}

/// Repository coordinating worker accounts, ledger queries, and balance derivations.
///
/// REUSES the domain [CalculateWorkerBalance] use case to guarantee formula consistency.
class WorkerLedgerRepository {
  final WorkerDao workerDao;
  final WorkEntryDao workEntryDao;
  final PaymentEntryDao paymentEntryDao;
  final CalculateWorkerBalance calculateBalance;

  const WorkerLedgerRepository({
    required this.workerDao,
    required this.workEntryDao,
    required this.paymentEntryDao,
    this.calculateBalance = const CalculateWorkerBalance(),
  });

  /// Computes the live balance for a worker directly from their ledger records.
  Future<WorkerBalance> getWorkerBalance(String workerId) async {
    final worker = await workerDao.getWorkerById(workerId);
    if (worker == null) {
      throw ValidationException('Worker with ID "$workerId" not found');
    }

    // Retrieve all entries (including voided and conflicted) so CalculateWorkerBalance
    // can evaluate invariants, count voided records, and detect sync conflicts.
    final workEntries = await workEntryDao.getWorkEntriesForWorker(workerId);
    final paymentEntries = await paymentEntryDao.getPaymentEntriesForWorker(
      workerId,
    );

    return calculateBalance.execute(
      workerId: workerId,
      openingBalance: worker.openingBalance,
      workEntries: workEntries,
      paymentEntries: paymentEntries,
    );
  }

  /// Retrieves chronological worker ledger history (work entries and payments combined)
  /// with exact derived running balances starting from the worker's opening balance.
  Future<List<LedgerTransactionItem>> getWorkerTransactionHistory(
    String workerId, {
    DateTime? startDate,
    DateTime? endDate,
    bool ascending = true,
  }) async {
    final worker = await workerDao.getWorkerById(workerId);
    if (worker == null) {
      throw ValidationException('Worker with ID "$workerId" not found');
    }

    // Always retrieve all historical entries ascending to accurately accumulate running balance
    final workEntries = await workEntryDao.getWorkEntriesForWorker(
      workerId,
      ascending: true,
    );

    final paymentEntries = await paymentEntryDao.getPaymentEntriesForWorker(
      workerId,
      ascending: true,
    );

    final runningMap = calculateLedgerRunningBalances(
      openingBalance: worker.openingBalance,
      workEntries: workEntries,
      paymentEntries: paymentEntries,
    );

    final List<LedgerTransactionItem> items = [
      ...workEntries.map(
        (w) =>
            WorkLedgerItem(w, runningBalance: runningMap[w.id] ?? Money.zero),
      ),
      ...paymentEntries.map(
        (p) => PaymentLedgerItem(
          p,
          runningBalance: runningMap[p.id] ?? Money.zero,
        ),
      ),
    ];

    items.sort((a, b) {
      final comp = a.date.compareTo(b.date);
      if (comp != 0) return comp;
      // Secondary sort: work entries before payments on the same date
      if (a is WorkLedgerItem && b is PaymentLedgerItem) return -1;
      if (a is PaymentLedgerItem && b is WorkLedgerItem) return 1;
      return a.id.compareTo(b.id);
    });

    var result = items;
    if (startDate != null || endDate != null) {
      result = result.where((item) {
        if (startDate != null && item.date.isBefore(startDate)) return false;
        if (endDate != null && item.date.isAfter(endDate)) return false;
        return true;
      }).toList();
    }

    if (!ascending) {
      result = result.reversed.toList();
    }

    return result;
  }
}
