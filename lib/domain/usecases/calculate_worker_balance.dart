import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker_balance.dart';

/// Usecase responsible for computing a worker's financial balance from their ledger.
///
/// NON-NEGOTIABLE FORMULA:
/// `Net balance = opening_balance + total_active_earnings − total_active_payments`
///
/// Positive: Money owed to worker.
/// Zero: Account fully settled.
/// Negative: Worker received advance or excess payment.
class CalculateWorkerBalance {
  const CalculateWorkerBalance();

  WorkerBalance execute({
    required String workerId,
    required Money openingBalance,
    required Iterable<WorkEntry> workEntries,
    required Iterable<PaymentEntry> paymentEntries,
  }) {
    var totalEarningsPaisa = 0;
    var totalPaymentsPaisa = 0;
    var activeWorkCount = 0;
    var activePaymentCount = 0;
    var voidedWorkCount = 0;
    var voidedPaymentCount = 0;
    var hasConflicts = false;

    // Process Work Entries
    for (final entry in workEntries) {
      if (entry.workerId != workerId) continue;

      if (entry.isVoided) {
        voidedWorkCount++;
        continue;
      }

      if (entry.isCorrected) {
        // Corrected historical records do not contribute; replacement active records do.
        continue;
      }

      if (entry.syncStatus == SyncStatus.conflict) {
        hasConflicts = true;
        // Conflicted entries are excluded from balance calculation until resolved
        continue;
      }

      if (entry.isActive) {
        totalEarningsPaisa += entry.earningsPaisa;
        activeWorkCount++;
      }
    }

    // Process Payment Entries
    for (final payment in paymentEntries) {
      if (payment.workerId != workerId) continue;

      if (payment.isVoided) {
        voidedPaymentCount++;
        continue;
      }

      if (payment.syncStatus == SyncStatus.conflict) {
        hasConflicts = true;
        // Conflicted payments are excluded from balance calculation until resolved
        continue;
      }

      if (payment.isActive) {
        totalPaymentsPaisa += payment.amountPaisa;
        activePaymentCount++;
      }
    }

    final totalActiveEarnings = Money.fromPaisa(totalEarningsPaisa);
    final totalActivePayments = Money.fromPaisa(totalPaymentsPaisa);

    // netBalance = openingBalance + totalActiveEarnings - totalActivePayments
    final netBalance =
        openingBalance + totalActiveEarnings - totalActivePayments;

    return WorkerBalance(
      workerId: workerId,
      openingBalance: openingBalance,
      totalActiveEarnings: totalActiveEarnings,
      totalActivePayments: totalActivePayments,
      netBalance: netBalance,
      activeWorkEntriesCount: activeWorkCount,
      activePaymentEntriesCount: activePaymentCount,
      voidedWorkEntriesCount: voidedWorkCount,
      voidedPaymentEntriesCount: voidedPaymentCount,
      hasPendingConflicts: hasConflicts,
    );
  }
}
