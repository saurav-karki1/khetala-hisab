import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';

/// Semantic classification of a worker's account balance.
enum BalanceStatus {
  /// Positive balance: money is owed TO the worker.
  owedToWorker,

  /// Zero balance: the account is fully settled.
  settled,

  /// Negative balance: worker received more than recorded earnings (advance / excess payment).
  advancePaid,
}

/// The computed financial balance and ledger summary for a worker.
///
/// FORMULA:
/// `netBalance = openingBalance + SUM(ACTIVE earnings) − SUM(ACTIVE payments)`
class WorkerBalance {
  final String workerId;
  final Money openingBalance;
  final Money totalActiveEarnings;
  final Money totalActivePayments;
  final Money netBalance;
  final int activeWorkEntriesCount;
  final int activePaymentEntriesCount;
  final int voidedWorkEntriesCount;
  final int voidedPaymentEntriesCount;

  /// True if any work or payment entry for this worker is currently in a sync conflict state.
  /// When true, the balance is flagged as uncertain until conflicts are resolved.
  final bool hasPendingConflicts;

  const WorkerBalance({
    required this.workerId,
    required this.openingBalance,
    required this.totalActiveEarnings,
    required this.totalActivePayments,
    required this.netBalance,
    required this.activeWorkEntriesCount,
    required this.activePaymentEntriesCount,
    this.voidedWorkEntriesCount = 0,
    this.voidedPaymentEntriesCount = 0,
    this.hasPendingConflicts = false,
  });

  /// Balance status: owedToWorker, settled, or advancePaid.
  BalanceStatus get status {
    if (netBalance.inPaisa > 0) return BalanceStatus.owedToWorker;
    if (netBalance.inPaisa < 0) return BalanceStatus.advancePaid;
    return BalanceStatus.settled;
  }

  bool get isOwedToWorker => status == BalanceStatus.owedToWorker;
  bool get isSettled => status == BalanceStatus.settled;
  bool get isAdvancePaid => status == BalanceStatus.advancePaid;

  /// Returns the positive advance amount if the balance is negative.
  Money get advanceAmount => isAdvancePaid ? netBalance.abs() : Money.zero;

  /// Returns the positive owed amount if the balance is positive.
  Money get owedAmount => isOwedToWorker ? netBalance : Money.zero;

  /// Descriptive balance summary formatted with paisa precision.
  String get statusDescription {
    switch (status) {
      case BalanceStatus.owedToWorker:
        return '${netBalance.formatPaisaPrecision()} owed to worker';
      case BalanceStatus.settled:
        return 'Account settled';
      case BalanceStatus.advancePaid:
        return '${advanceAmount.formatPaisaPrecision()} advance paid';
    }
  }

  @override
  String toString() =>
      'WorkerBalance($workerId: net=${netBalance.formatPaisaPrecision()}, '
      'earnings=${totalActiveEarnings.formatPaisaPrecision()}, '
      'payments=${totalActivePayments.formatPaisaPrecision()}, '
      'conflicts=$hasPendingConflicts)';
}
