// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Digital Khetala Hisab-Kitab';

  @override
  String get dashboard => 'Dashboard';

  @override
  String get workers => 'Workers';

  @override
  String get workEntries => 'Work Entries';

  @override
  String get payments => 'Payments';

  @override
  String get reports => 'Reports';

  @override
  String get adminPanel => 'Admin Panel';

  @override
  String get balance => 'Balance';

  @override
  String balanceOwedToWorker(String amount) {
    return 'रू $amount owed to worker';
  }

  @override
  String get balanceSettled => 'Account settled';

  @override
  String balanceAdvance(String amount) {
    return 'रू $amount advance paid';
  }

  @override
  String get syncAllSynced => 'All synced';

  @override
  String syncPending(int count) {
    return '$count records pending sync';
  }

  @override
  String get syncError => 'Sync error — tap for details';

  @override
  String get syncQuotaExceeded =>
      'Cloud sync temporarily unavailable. Records saved locally.';

  @override
  String get syncConflicts => 'Conflicts require attention';

  @override
  String get exportData => 'Export / Backup Data';

  @override
  String get importData => 'Import / Restore from Backup';

  @override
  String lastExport(String timestamp) {
    return 'Last export: $timestamp';
  }

  @override
  String get noExportWarning =>
      'No backup exported in the last 7 days. Export your data now.';

  @override
  String confirmTypeToConfirm(String word) {
    return 'Type $word to confirm';
  }

  @override
  String get errorChecksumMismatch =>
      'Backup file is corrupted (checksum mismatch). Do not restore from this file.';

  @override
  String errorImportValidation(String reason) {
    return 'Import failed: $reason';
  }

  @override
  String get pdfReadOnlyNotice =>
      'Generating this PDF does not mark the account as paid or settled.';

  @override
  String get activeWorkers => 'Active Workers';

  @override
  String get totalOwed => 'Total Owed to Workers';

  @override
  String get totalAdvances => 'Total Advances Paid';

  @override
  String get quickActions => 'Quick Actions';

  @override
  String get addWorker => 'Add Worker';

  @override
  String get recordWork => 'Record Work';

  @override
  String get recordPayment => 'Record Payment';

  @override
  String get recentActivity => 'Recent Activity';

  @override
  String get noRecentActivity => 'No recent activity yet.';

  @override
  String get viewAll => 'View All';

  @override
  String get searchWorkers => 'Search workers by name...';

  @override
  String get noWorkersFound => 'No workers found matching your search.';

  @override
  String get noWorkersYet => 'No workers registered yet.';

  @override
  String get addFirstWorker => 'Tap below to add your first worker.';

  @override
  String get workerName => 'Worker Name';

  @override
  String get phoneOptional => 'Phone Number (Optional)';

  @override
  String get openingBalance => 'Opening Balance (Whole Rupees)';

  @override
  String get openingBalanceHint => 'Enter prior ledger balance (0 if none)';

  @override
  String get openingBalanceType => 'Opening Balance Type';

  @override
  String get owedToWorker => 'Owed to Worker';

  @override
  String get advancePaid => 'Advance / Excess Paid';

  @override
  String get isActive => 'Active Account';

  @override
  String get editWorker => 'Edit Worker';

  @override
  String get workerDetails => 'Worker Details';

  @override
  String get workHistory => 'Work History';

  @override
  String get paymentHistory => 'Payment History';

  @override
  String get noWorkRecords => 'No work records recorded for this worker.';

  @override
  String get noPaymentRecords => 'No payments recorded for this worker.';

  @override
  String get saveWorker => 'Save Worker';

  @override
  String get workerSaved => 'Worker saved successfully.';

  @override
  String get workTypesTitle => 'Work Types & Rates';

  @override
  String get addWorkType => 'Add Work Type';

  @override
  String get editWorkType => 'Edit Work Type';

  @override
  String get nameEnglish => 'Name (English)';

  @override
  String get nameNepali => 'Name (Nepali)';

  @override
  String get defaultRate => 'Default Rate (रू per unit)';

  @override
  String get unitEnglish => 'Unit (English, e.g. day, kg)';

  @override
  String get unitNepali => 'Unit (Nepali, e.g. दिन, किलो)';

  @override
  String get saveWorkType => 'Save Work Type';

  @override
  String get workTypeSaved => 'Work type saved successfully.';

  @override
  String get rateOverrides => 'Rate Overrides';

  @override
  String get addRateOverride => 'Add Rate Override';

  @override
  String get overrideRate => 'Custom Rate (रू per unit)';

  @override
  String get effectiveFrom => 'Effective From Date';

  @override
  String get effectiveTo => 'Effective To Date (Optional)';

  @override
  String get noOverrides => 'No custom rate overrides configured.';

  @override
  String get saveRateOverride => 'Save Rate Override';

  @override
  String get rateOverrideSaved => 'Rate override saved successfully.';

  @override
  String get recordWorkTitle => 'Record Work Entry';

  @override
  String get selectWorker => 'Select Worker';

  @override
  String get selectWorkType => 'Select Work Type';

  @override
  String get workDate => 'Work Date';

  @override
  String get attendanceType => 'Attendance Type';

  @override
  String get fullDay => 'Full Day';

  @override
  String get partialDay => 'Partial Day';

  @override
  String get manualAttendance => 'Manual';

  @override
  String get workAmount => 'Work Quantity / Amount';

  @override
  String get workAmountHint => 'e.g. 1, 1.5, 0.5';

  @override
  String get applicableRate => 'Applicable Rate';

  @override
  String get customOverrideApplied => 'Custom worker rate override applied';

  @override
  String get manualEarningsToggle => 'Manual Earnings Override';

  @override
  String get manualEarningsAmount => 'Manual Earnings (Whole Rupees)';

  @override
  String get earningsPreview => 'Earnings Preview';

  @override
  String get notesOptional => 'Notes (Optional)';

  @override
  String get saveWorkEntry => 'Save Work Record';

  @override
  String get workEntrySaved => 'Work entry recorded successfully.';

  @override
  String get recordPaymentTitle => 'Record Payment';

  @override
  String get paymentDate => 'Payment Date';

  @override
  String get paymentType => 'Payment Type';

  @override
  String get regularPayment => 'Regular Payment (ज्याला भुक्तानी)';

  @override
  String get advancePayment => 'Advance Payment (पेश्की)';

  @override
  String get excessRecovery => 'Excess Recovery (फिर्ता)';

  @override
  String get paymentAmount => 'Payment Amount (Whole Rupees)';

  @override
  String get paymentAmountHint => 'e.g. 500, 1000';

  @override
  String get savePayment => 'Save Payment';

  @override
  String get paymentSaved => 'Payment recorded successfully.';

  @override
  String get transactions => 'Transactions';

  @override
  String get transactionHistory => 'Transaction History';

  @override
  String get filterAll => 'All';

  @override
  String get filterWork => 'Work Only';

  @override
  String get filterPayments => 'Payments Only';

  @override
  String get statusActive => 'Active';

  @override
  String get statusVoided => 'Voided';

  @override
  String get statusCorrected => 'Corrected';

  @override
  String get voidEntry => 'Void Entry';

  @override
  String get voidReason => 'Reason for Voiding (Mandatory)';

  @override
  String get voidReasonHint =>
      'e.g. Duplicate entry, incorrect worker selected';

  @override
  String get confirmVoid => 'Confirm Void';

  @override
  String get entryVoided => 'Entry marked as voided.';

  @override
  String get correctEntry => 'Correct Entry';

  @override
  String get entryCorrected => 'Entry marked as corrected.';

  @override
  String get noTransactions => 'No transactions found matching the filter.';

  @override
  String get settings => 'Settings';

  @override
  String get language => 'Language / भाषा';

  @override
  String get theme => 'Theme';

  @override
  String get themeSystem => 'System Default';

  @override
  String get themeLight => 'Light Theme';

  @override
  String get themeDark => 'Dark Theme';

  @override
  String get householdInfo => 'Household / Farm Information';

  @override
  String get backupSection => 'Offline Backup & Recovery';

  @override
  String get exportBackup => 'Export Backup File (JSON)';

  @override
  String get exportSubtitle =>
      'Save an encrypted JSON backup file with SHA-256 integrity checksum.';

  @override
  String get restoreBackup => 'Restore / Import from Backup';

  @override
  String get restoreSubtitle =>
      'Merge records from a previous backup file into local storage.';

  @override
  String backupExportSuccess(String filename) {
    return 'Backup exported successfully: $filename';
  }

  @override
  String get restorePreviewTitle => 'Confirm Backup Restoration';

  @override
  String restorePreviewText(int newCount, int duplicateCount) {
    return 'This backup contains $newCount new records and $duplicateCount records already stored locally.';
  }

  @override
  String get restoreMergeNotice =>
      'Safe Merge Policy: Existing financial records will NOT be overwritten or deleted. Duplicates will be safely skipped.';

  @override
  String restoreSuccess(int inserted, int skipped) {
    return 'Restored successfully: $inserted records added, $skipped duplicate records skipped.';
  }

  @override
  String get auditLogs => 'Audit Trail Log';

  @override
  String get auditLogsTitle => 'System Audit Trail';

  @override
  String get noAuditEvents => 'No audit events logged yet.';

  @override
  String get cancel => 'Cancel';

  @override
  String get confirm => 'Confirm';

  @override
  String get save => 'Save';

  @override
  String get loading => 'Loading data...';

  @override
  String error(String error) {
    return 'Error: $error';
  }

  @override
  String get retry => 'Retry';

  @override
  String get requiredField => 'This field is required';

  @override
  String get invalidAmount => 'Please enter a valid whole rupee amount';

  @override
  String get invalidNumber => 'Please enter a valid positive number';

  @override
  String get accountSection => 'Account & Sync Session';

  @override
  String signedInAs(String email) {
    return 'Signed in as $email';
  }

  @override
  String get guestMode => 'Offline / Guest Mode';

  @override
  String get guestModeSubtitle =>
      'All records are stored locally on this device.';

  @override
  String get signIn => 'Sign In';

  @override
  String get signUp => 'Create Account';

  @override
  String get signOut => 'Sign Out';

  @override
  String get signOutConfirmTitle => 'Sign Out';

  @override
  String get signOutConfirmMessage =>
      'Signing out will not delete your local records or change your local household.';

  @override
  String get email => 'Email Address';

  @override
  String get password => 'Password';

  @override
  String get confirmPassword => 'Confirm Password';

  @override
  String get signInWithGoogle => 'Sign in with Google';

  @override
  String get continueOffline => 'Continue Offline';

  @override
  String get dontHaveAccount => 'Don\'t have an account? Sign Up';

  @override
  String get alreadyHaveAccount => 'Already have an account? Sign In';

  @override
  String get passwordsDoNotMatch => 'Passwords do not match';

  @override
  String get passwordTooShort => 'Password must be at least 6 characters';

  @override
  String get invalidEmail => 'Please enter a valid email address';

  @override
  String get signInSuccess => 'Signed in successfully';

  @override
  String get signUpSuccess => 'Account created successfully';

  @override
  String get signOutSuccess => 'Signed out successfully';

  @override
  String get linkHousehold => 'Link Household to Cloud';

  @override
  String get linkHouseholdSubtitle =>
      'Link this local household to your Firebase account to enable multi-device sync and cloud backup.';

  @override
  String get linkHouseholdAction => 'Link to My Account';

  @override
  String get linkHouseholdConfirmTitle => 'Link Household to Cloud';

  @override
  String linkHouseholdConfirmMessage(String email) {
    return 'This will link this household to your account ($email). All local records will be registered under your identity for cloud synchronization. This action is recorded in the audit log.\n\nType LINK to confirm:';
  }

  @override
  String get typeLinkToConfirm => 'Type LINK to confirm';

  @override
  String get linkHouseholdSuccess =>
      'Household linked to your account successfully.';

  @override
  String get householdLinkedBadge => 'Linked to Cloud (Owner)';

  @override
  String get cloudSyncSection => 'Cloud Synchronization';

  @override
  String get syncNow => 'Sync Now';

  @override
  String get syncing => 'Synchronizing with cloud...';

  @override
  String syncSuccess(int count) {
    return 'Synced successfully ($count records pushed).';
  }

  @override
  String pendingChangesCount(int count) {
    return '$count changes pending cloud upload';
  }

  @override
  String get syncAllUpToDate => 'All records synced with cloud.';

  @override
  String get workTypes => 'Work Types';

  @override
  String get monthlyTotal => 'Monthly Total';

  @override
  String recordsCount(int count) {
    return '$count records';
  }

  @override
  String daysWorked(String days) {
    return '$days days';
  }

  @override
  String get workRecordDetails => 'Work Record Details';

  @override
  String get task => 'Task';

  @override
  String get balanceConflictWarning =>
      'Balance uncertain — unresolved sync conflicts exist. Conflicted entries are excluded until resolved.';

  @override
  String conflictsPending(int count) {
    return 'Conflicts Pending ($count)';
  }

  @override
  String get conflictsRequireAttention =>
      'Sync conflicts require manual resolution.';

  @override
  String get conflictResolution => 'Conflict Resolution';

  @override
  String get noConflictsPending => 'No Pending Conflicts';

  @override
  String get noConflictsDescription =>
      'All financial records and settings are fully reconciled across your devices.';

  @override
  String get resolveConflict => 'Resolve Conflict';

  @override
  String get reviewConflicts => 'Review Conflicts';

  @override
  String get thisDevice => 'This Phone';

  @override
  String get cloudVersion => 'Cloud / Other Phone';

  @override
  String get keepThisVersion => 'Keep This Phone\'s Version';

  @override
  String get applyCloudVersion => 'Apply Cloud Version';

  @override
  String get conflictResolved => 'Conflict resolved successfully.';

  @override
  String get confirmResolutionTitle => 'Confirm Choice';

  @override
  String get confirmResolutionMessage =>
      'Are you sure? This choice will be logged in the audit trail and synced across devices.';

  @override
  String get cloudHouseholdFoundTitle => 'Cloud Household Available';

  @override
  String cloudHouseholdFoundSubtitle(String name) {
    return 'Found \'$name\' linked to your Google account.';
  }

  @override
  String get connectAndSync => 'Connect & Download Data';

  @override
  String connectHouseholdConfirmTitle(String name) {
    return 'Connect to $name?';
  }

  @override
  String get connectHouseholdConfirmMessage =>
      'This phone will download all workers, rates, and transaction history from your shared Google account. Local records will remain safe.';

  @override
  String cloudConnectedSuccess(String name) {
    return 'Connected to $name and data downloaded.';
  }

  @override
  String get generateStatement => 'Statement (PDF)';

  @override
  String get statementTitle => 'Worker Statement';

  @override
  String get periodAllTime => 'All Time';

  @override
  String get periodThisMonth => 'This Month (BS)';

  @override
  String get periodCustom => 'Custom Period';

  @override
  String get preparingLedger => 'Preparing your ledger...';

  @override
  String get appTagline => 'Offline Agricultural Accounting';

  @override
  String get deleteWorkEntry => 'Delete Work Entry';

  @override
  String get totalEarnings => 'Total Earnings';

  @override
  String deleteWorkEntryWarning(String amount) {
    return 'Deleting this entry will remove $amount from the worker\'s earnings and balance, and update dashboard totals. This action will be recorded in the audit log.';
  }

  @override
  String get deleteWorkEntrySuccess => 'Work entry deleted successfully.';

  @override
  String get archiveWorker => 'Archive Worker';

  @override
  String archiveWorkerPrompt(String name) {
    return 'Archive \"$name\"? The worker will be hidden from active lists and attendance forms. All work records, payments, and balance history will be preserved. You can restore them anytime from the Archived list.';
  }

  @override
  String get restoreWorker => 'Restore Worker';

  @override
  String get restoreWorkerSuccess => 'Worker restored to active list.';

  @override
  String get workerArchivedSuccess => 'Worker archived successfully.';

  @override
  String get deleteWorker => 'Permanently Delete Worker';

  @override
  String get deleteWorkerPermanentBlocked => 'Permanent Deletion Blocked';

  @override
  String deleteWorkerBlockedReason(
    int workCount,
    int payCount,
    String balance,
  ) {
    return 'This worker has existing financial records ($workCount work entries, $payCount payments, balance: $balance). In accordance with financial accounting standards and data integrity rules, workers with financial records cannot be permanently deleted. You can Archive this worker instead to hide them while keeping all records intact.';
  }

  @override
  String get archiveWorkerInstead => 'Archive Worker Instead';

  @override
  String get deleteWorkerConfirmTitle => 'Confirm Permanent Deletion';

  @override
  String deleteWorkerConfirmWarning(String name) {
    return 'Are you sure you want to permanently delete \"$name\"? This worker has 0 financial records and will be completely deleted from this device and the cloud. This action CANNOT be undone.';
  }

  @override
  String get reauthOwnerTitle => 'Account Owner Verification';

  @override
  String get reauthOwnerPrompt =>
      'To authorize this permanent deletion, verify your account ownership.';

  @override
  String get reauthWithGoogle => 'Verify with Google';

  @override
  String get reauthWithPassword => 'Verify with Password';

  @override
  String get enterPasswordPrompt =>
      'Enter your account password to authorize deletion:';

  @override
  String get typeDeleteToConfirm => 'Type DELETE to confirm:';

  @override
  String get workerDeletedSuccess => 'Worker permanently deleted.';

  @override
  String get archivedBadge => 'Archived';

  @override
  String get activeTab => 'Active';

  @override
  String get archivedTab => 'Archived';

  @override
  String get noArchivedWorkers => 'No archived workers';

  @override
  String get archivedWorkerBanner =>
      'This worker is archived and hidden from active lists.';

  @override
  String get dailyReminders => 'Daily Work Reminders';

  @override
  String get dailyRemindersSubtitle =>
      'Receive daily reminders at 5:00 PM and 8:00 PM to record work entries.';

  @override
  String get remindersEnabledNotice =>
      'Reminders active: 5:00 PM & 8:00 PM daily';

  @override
  String get remindersDisabledNotice => 'Reminders are turned off';

  @override
  String get produce => 'Produce';

  @override
  String get produceDashboard => 'Produce Dashboard';

  @override
  String get merchants => 'Merchants';

  @override
  String get monthlyRecords => 'Monthly Records';

  @override
  String get settlement => 'Settlement';

  @override
  String get addMerchant => 'Add Merchant';

  @override
  String get editMerchant => 'Edit Merchant';

  @override
  String get merchantName => 'Merchant Name';

  @override
  String get merchantNameRequired => 'Merchant name is required';

  @override
  String get deliveries => 'Deliveries';

  @override
  String get recordDelivery => 'Record Delivery';

  @override
  String get deliveryDate => 'Delivery Date';

  @override
  String get addProduct => 'Add Product';

  @override
  String get productName => 'Product Name';

  @override
  String get quantity => 'Quantity';

  @override
  String get unit => 'Unit';

  @override
  String get unsettledProduce => 'Unsettled Produce';

  @override
  String get reconcileQuantity => 'Reconcile Quantity';

  @override
  String get reconciledPeriod => 'Reconciled Period';

  @override
  String get agreedAmount => 'Agreed Total Amount (NPR)';

  @override
  String get amountReceivedToday => 'Amount Received Today (NPR)';

  @override
  String get remainingAmount => 'Remaining Balance';

  @override
  String get statusUnpaid => 'Unpaid';

  @override
  String get statusPartial => 'Partially Paid';

  @override
  String get statusPaid => 'Fully Paid';

  @override
  String get outstandingProduceReport => 'Outstanding Produce Report';

  @override
  String get outstandingPaymentReport => 'Outstanding Payment Report';

  @override
  String get settlementReceipt => 'Settlement Receipt';

  @override
  String get allTimeReport => 'All-Time Produce Report';

  @override
  String get yearlyIncomeSummary => 'Yearly Income Summary';

  @override
  String get noMerchantsFound => 'No merchants found';

  @override
  String get noDeliveriesFound => 'No deliveries found';

  @override
  String get noSettlementsFound => 'No settlements found';

  @override
  String get settleSelected => 'Settle Selected Items';

  @override
  String get selectItemsToSettle => 'Select items to reconcile';

  @override
  String get customUnit => 'Custom Unit';

  @override
  String get notes => 'Notes';

  @override
  String get searchWorkTypes => 'Search work types...';

  @override
  String get noWorkTypesFound => 'No matching work types found.';

  @override
  String get noWorkTypesYet => 'No work types added yet.';
}
