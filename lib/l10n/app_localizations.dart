import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ne.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ne'),
  ];

  /// Application title
  ///
  /// In en, this message translates to:
  /// **'Digital Khetala Hisab-Kitab'**
  String get appTitle;

  /// Main dashboard screen title
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboard;

  /// Workers section label
  ///
  /// In en, this message translates to:
  /// **'Workers'**
  String get workers;

  /// Work entries section label
  ///
  /// In en, this message translates to:
  /// **'Work Entries'**
  String get workEntries;

  /// Payments section label
  ///
  /// In en, this message translates to:
  /// **'Payments'**
  String get payments;

  /// Reports section label
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get reports;

  /// Administrative panel screen title
  ///
  /// In en, this message translates to:
  /// **'Admin Panel'**
  String get adminPanel;

  /// Balance label
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get balance;

  /// Positive balance — money owed to worker
  ///
  /// In en, this message translates to:
  /// **'रू {amount} owed to worker'**
  String balanceOwedToWorker(String amount);

  /// Zero balance
  ///
  /// In en, this message translates to:
  /// **'Account settled'**
  String get balanceSettled;

  /// Negative balance — worker has received more than earned
  ///
  /// In en, this message translates to:
  /// **'रू {amount} advance paid'**
  String balanceAdvance(String amount);

  /// Sync status: all records synced
  ///
  /// In en, this message translates to:
  /// **'All synced'**
  String get syncAllSynced;

  /// Sync status: records awaiting upload
  ///
  /// In en, this message translates to:
  /// **'{count} records pending sync'**
  String syncPending(int count);

  /// Sync status: error occurred
  ///
  /// In en, this message translates to:
  /// **'Sync error — tap for details'**
  String get syncError;

  /// Firestore free-tier quota exceeded
  ///
  /// In en, this message translates to:
  /// **'Cloud sync temporarily unavailable. Records saved locally.'**
  String get syncQuotaExceeded;

  /// Sync status: unresolved conflicts
  ///
  /// In en, this message translates to:
  /// **'Conflicts require attention'**
  String get syncConflicts;

  /// Admin panel: export action label
  ///
  /// In en, this message translates to:
  /// **'Export / Backup Data'**
  String get exportData;

  /// Admin panel: import action label
  ///
  /// In en, this message translates to:
  /// **'Import / Restore from Backup'**
  String get importData;

  /// Shows when the last export was done
  ///
  /// In en, this message translates to:
  /// **'Last export: {timestamp}'**
  String lastExport(String timestamp);

  /// Warning shown when no recent export exists
  ///
  /// In en, this message translates to:
  /// **'No backup exported in the last 7 days. Export your data now.'**
  String get noExportWarning;

  /// Two-step confirmation instruction
  ///
  /// In en, this message translates to:
  /// **'Type {word} to confirm'**
  String confirmTypeToConfirm(String word);

  /// Import integrity check failure
  ///
  /// In en, this message translates to:
  /// **'Backup file is corrupted (checksum mismatch). Do not restore from this file.'**
  String get errorChecksumMismatch;

  /// Import schema validation failure
  ///
  /// In en, this message translates to:
  /// **'Import failed: {reason}'**
  String errorImportValidation(String reason);

  /// Notice shown before PDF generation
  ///
  /// In en, this message translates to:
  /// **'Generating this PDF does not mark the account as paid or settled.'**
  String get pdfReadOnlyNotice;

  /// Active workers metric
  ///
  /// In en, this message translates to:
  /// **'Active Workers'**
  String get activeWorkers;

  /// Total earnings owed to workers
  ///
  /// In en, this message translates to:
  /// **'Total Owed to Workers'**
  String get totalOwed;

  /// Total advances paid to workers
  ///
  /// In en, this message translates to:
  /// **'Total Advances Paid'**
  String get totalAdvances;

  /// Quick actions section title
  ///
  /// In en, this message translates to:
  /// **'Quick Actions'**
  String get quickActions;

  /// Add worker action
  ///
  /// In en, this message translates to:
  /// **'Add Worker'**
  String get addWorker;

  /// Record work action
  ///
  /// In en, this message translates to:
  /// **'Record Work'**
  String get recordWork;

  /// Record payment action
  ///
  /// In en, this message translates to:
  /// **'Record Payment'**
  String get recordPayment;

  /// Recent activity section title
  ///
  /// In en, this message translates to:
  /// **'Recent Activity'**
  String get recentActivity;

  /// Empty state for recent activity
  ///
  /// In en, this message translates to:
  /// **'No recent activity yet.'**
  String get noRecentActivity;

  /// View all link
  ///
  /// In en, this message translates to:
  /// **'View All'**
  String get viewAll;

  /// Worker search placeholder
  ///
  /// In en, this message translates to:
  /// **'Search workers by name...'**
  String get searchWorkers;

  /// Worker search empty state
  ///
  /// In en, this message translates to:
  /// **'No workers found matching your search.'**
  String get noWorkersFound;

  /// Empty worker list message
  ///
  /// In en, this message translates to:
  /// **'No workers registered yet.'**
  String get noWorkersYet;

  /// Call to action for empty worker list
  ///
  /// In en, this message translates to:
  /// **'Tap below to add your first worker.'**
  String get addFirstWorker;

  /// Worker name field
  ///
  /// In en, this message translates to:
  /// **'Worker Name'**
  String get workerName;

  /// Worker phone field
  ///
  /// In en, this message translates to:
  /// **'Phone Number (Optional)'**
  String get phoneOptional;

  /// Worker opening balance input
  ///
  /// In en, this message translates to:
  /// **'Opening Balance (Whole Rupees)'**
  String get openingBalance;

  /// Opening balance field hint
  ///
  /// In en, this message translates to:
  /// **'Enter prior ledger balance (0 if none)'**
  String get openingBalanceHint;

  /// Type of opening balance
  ///
  /// In en, this message translates to:
  /// **'Opening Balance Type'**
  String get openingBalanceType;

  /// Option for opening balance owed
  ///
  /// In en, this message translates to:
  /// **'Owed to Worker'**
  String get owedToWorker;

  /// Option for opening balance advance
  ///
  /// In en, this message translates to:
  /// **'Advance / Excess Paid'**
  String get advancePaid;

  /// Worker active switch label
  ///
  /// In en, this message translates to:
  /// **'Active Account'**
  String get isActive;

  /// Edit worker title
  ///
  /// In en, this message translates to:
  /// **'Edit Worker'**
  String get editWorker;

  /// Worker profile details title
  ///
  /// In en, this message translates to:
  /// **'Worker Details'**
  String get workerDetails;

  /// Work history tab
  ///
  /// In en, this message translates to:
  /// **'Work History'**
  String get workHistory;

  /// Payment history tab
  ///
  /// In en, this message translates to:
  /// **'Payment History'**
  String get paymentHistory;

  /// Empty work records state
  ///
  /// In en, this message translates to:
  /// **'No work records recorded for this worker.'**
  String get noWorkRecords;

  /// Empty payment records state
  ///
  /// In en, this message translates to:
  /// **'No payments recorded for this worker.'**
  String get noPaymentRecords;

  /// Save worker button
  ///
  /// In en, this message translates to:
  /// **'Save Worker'**
  String get saveWorker;

  /// Worker save snackbar
  ///
  /// In en, this message translates to:
  /// **'Worker saved successfully.'**
  String get workerSaved;

  /// Work types screen title
  ///
  /// In en, this message translates to:
  /// **'Work Types & Rates'**
  String get workTypesTitle;

  /// Add work type action
  ///
  /// In en, this message translates to:
  /// **'Add Work Type'**
  String get addWorkType;

  /// Edit work type title
  ///
  /// In en, this message translates to:
  /// **'Edit Work Type'**
  String get editWorkType;

  /// English name field
  ///
  /// In en, this message translates to:
  /// **'Name (English)'**
  String get nameEnglish;

  /// Nepali name field
  ///
  /// In en, this message translates to:
  /// **'Name (Nepali)'**
  String get nameNepali;

  /// Default rate field
  ///
  /// In en, this message translates to:
  /// **'Default Rate (रू per unit)'**
  String get defaultRate;

  /// English unit field
  ///
  /// In en, this message translates to:
  /// **'Unit (English, e.g. day, kg)'**
  String get unitEnglish;

  /// Nepali unit field
  ///
  /// In en, this message translates to:
  /// **'Unit (Nepali, e.g. दिन, किलो)'**
  String get unitNepali;

  /// Save work type button
  ///
  /// In en, this message translates to:
  /// **'Save Work Type'**
  String get saveWorkType;

  /// Work type saved snackbar
  ///
  /// In en, this message translates to:
  /// **'Work type saved successfully.'**
  String get workTypeSaved;

  /// Rate overrides screen/button label
  ///
  /// In en, this message translates to:
  /// **'Rate Overrides'**
  String get rateOverrides;

  /// Add rate override action
  ///
  /// In en, this message translates to:
  /// **'Add Rate Override'**
  String get addRateOverride;

  /// Rate override amount field
  ///
  /// In en, this message translates to:
  /// **'Custom Rate (रू per unit)'**
  String get overrideRate;

  /// Rate override start date
  ///
  /// In en, this message translates to:
  /// **'Effective From Date'**
  String get effectiveFrom;

  /// Rate override end date
  ///
  /// In en, this message translates to:
  /// **'Effective To Date (Optional)'**
  String get effectiveTo;

  /// Empty rate overrides state
  ///
  /// In en, this message translates to:
  /// **'No custom rate overrides configured.'**
  String get noOverrides;

  /// Save rate override button
  ///
  /// In en, this message translates to:
  /// **'Save Rate Override'**
  String get saveRateOverride;

  /// Rate override saved snackbar
  ///
  /// In en, this message translates to:
  /// **'Rate override saved successfully.'**
  String get rateOverrideSaved;

  /// Record work screen title
  ///
  /// In en, this message translates to:
  /// **'Record Work Entry'**
  String get recordWorkTitle;

  /// Worker dropdown label
  ///
  /// In en, this message translates to:
  /// **'Select Worker'**
  String get selectWorker;

  /// Work type dropdown label
  ///
  /// In en, this message translates to:
  /// **'Select Work Type'**
  String get selectWorkType;

  /// Work date picker label
  ///
  /// In en, this message translates to:
  /// **'Work Date'**
  String get workDate;

  /// Attendance type dropdown label
  ///
  /// In en, this message translates to:
  /// **'Attendance Type'**
  String get attendanceType;

  /// Full day attendance option
  ///
  /// In en, this message translates to:
  /// **'Full Day'**
  String get fullDay;

  /// Partial day attendance option
  ///
  /// In en, this message translates to:
  /// **'Partial Day'**
  String get partialDay;

  /// Manual attendance option
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get manualAttendance;

  /// Quantity input label
  ///
  /// In en, this message translates to:
  /// **'Work Quantity / Amount'**
  String get workAmount;

  /// Quantity input hint
  ///
  /// In en, this message translates to:
  /// **'e.g. 1, 1.5, 0.5'**
  String get workAmountHint;

  /// Applicable rate label
  ///
  /// In en, this message translates to:
  /// **'Applicable Rate'**
  String get applicableRate;

  /// Indicator when override rate applies
  ///
  /// In en, this message translates to:
  /// **'Custom worker rate override applied'**
  String get customOverrideApplied;

  /// Switch for manual earnings override
  ///
  /// In en, this message translates to:
  /// **'Manual Earnings Override'**
  String get manualEarningsToggle;

  /// Manual earnings input label
  ///
  /// In en, this message translates to:
  /// **'Manual Earnings (Whole Rupees)'**
  String get manualEarningsAmount;

  /// Earnings calculation preview label
  ///
  /// In en, this message translates to:
  /// **'Earnings Preview'**
  String get earningsPreview;

  /// Notes input label
  ///
  /// In en, this message translates to:
  /// **'Notes (Optional)'**
  String get notesOptional;

  /// Save work entry button
  ///
  /// In en, this message translates to:
  /// **'Save Work Record'**
  String get saveWorkEntry;

  /// Work entry saved snackbar
  ///
  /// In en, this message translates to:
  /// **'Work entry recorded successfully.'**
  String get workEntrySaved;

  /// Record payment screen title
  ///
  /// In en, this message translates to:
  /// **'Record Payment'**
  String get recordPaymentTitle;

  /// Payment date picker label
  ///
  /// In en, this message translates to:
  /// **'Payment Date'**
  String get paymentDate;

  /// Payment type dropdown label
  ///
  /// In en, this message translates to:
  /// **'Payment Type'**
  String get paymentType;

  /// Payment type regular
  ///
  /// In en, this message translates to:
  /// **'Regular Payment (ज्याला भुक्तानी)'**
  String get regularPayment;

  /// Payment type advance
  ///
  /// In en, this message translates to:
  /// **'Advance Payment (पेश्की)'**
  String get advancePayment;

  /// Payment type recovery
  ///
  /// In en, this message translates to:
  /// **'Excess Recovery (फिर्ता)'**
  String get excessRecovery;

  /// Payment amount field
  ///
  /// In en, this message translates to:
  /// **'Payment Amount (Whole Rupees)'**
  String get paymentAmount;

  /// Payment amount field hint
  ///
  /// In en, this message translates to:
  /// **'e.g. 500, 1000'**
  String get paymentAmountHint;

  /// Save payment button
  ///
  /// In en, this message translates to:
  /// **'Save Payment'**
  String get savePayment;

  /// Payment saved snackbar
  ///
  /// In en, this message translates to:
  /// **'Payment recorded successfully.'**
  String get paymentSaved;

  /// Transactions navigation label
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get transactions;

  /// Transaction history title
  ///
  /// In en, this message translates to:
  /// **'Transaction History'**
  String get transactionHistory;

  /// Filter option all
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// Filter option work
  ///
  /// In en, this message translates to:
  /// **'Work Only'**
  String get filterWork;

  /// Filter option payments
  ///
  /// In en, this message translates to:
  /// **'Payments Only'**
  String get filterPayments;

  /// Entry status active
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get statusActive;

  /// Entry status voided
  ///
  /// In en, this message translates to:
  /// **'Voided'**
  String get statusVoided;

  /// Entry status corrected
  ///
  /// In en, this message translates to:
  /// **'Corrected'**
  String get statusCorrected;

  /// Void entry action
  ///
  /// In en, this message translates to:
  /// **'Void Entry'**
  String get voidEntry;

  /// Void reason label
  ///
  /// In en, this message translates to:
  /// **'Reason for Voiding (Mandatory)'**
  String get voidReason;

  /// Void reason field hint
  ///
  /// In en, this message translates to:
  /// **'e.g. Duplicate entry, incorrect worker selected'**
  String get voidReasonHint;

  /// Confirm void button
  ///
  /// In en, this message translates to:
  /// **'Confirm Void'**
  String get confirmVoid;

  /// Void success snackbar
  ///
  /// In en, this message translates to:
  /// **'Entry marked as voided.'**
  String get entryVoided;

  /// Correct entry action
  ///
  /// In en, this message translates to:
  /// **'Correct Entry'**
  String get correctEntry;

  /// Correction success snackbar
  ///
  /// In en, this message translates to:
  /// **'Entry marked as corrected.'**
  String get entryCorrected;

  /// Empty transactions message
  ///
  /// In en, this message translates to:
  /// **'No transactions found matching the filter.'**
  String get noTransactions;

  /// Settings navigation title
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// Language setting label
  ///
  /// In en, this message translates to:
  /// **'Language / भाषा'**
  String get language;

  /// Theme setting label
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// System theme option
  ///
  /// In en, this message translates to:
  /// **'System Default'**
  String get themeSystem;

  /// Light theme option
  ///
  /// In en, this message translates to:
  /// **'Light Theme'**
  String get themeLight;

  /// Dark theme option
  ///
  /// In en, this message translates to:
  /// **'Dark Theme'**
  String get themeDark;

  /// Household section title
  ///
  /// In en, this message translates to:
  /// **'Household / Farm Information'**
  String get householdInfo;

  /// Backup section title
  ///
  /// In en, this message translates to:
  /// **'Offline Backup & Recovery'**
  String get backupSection;

  /// Export button title
  ///
  /// In en, this message translates to:
  /// **'Export Backup File (JSON)'**
  String get exportBackup;

  /// Export button subtitle
  ///
  /// In en, this message translates to:
  /// **'Save an encrypted JSON backup file with SHA-256 integrity checksum.'**
  String get exportSubtitle;

  /// Restore button title
  ///
  /// In en, this message translates to:
  /// **'Restore / Import from Backup'**
  String get restoreBackup;

  /// Restore button subtitle
  ///
  /// In en, this message translates to:
  /// **'Merge records from a previous backup file into local storage.'**
  String get restoreSubtitle;

  /// Backup export success message
  ///
  /// In en, this message translates to:
  /// **'Backup exported successfully: {filename}'**
  String backupExportSuccess(String filename);

  /// Restore preview dialog title
  ///
  /// In en, this message translates to:
  /// **'Confirm Backup Restoration'**
  String get restorePreviewTitle;

  /// Restore preview counts
  ///
  /// In en, this message translates to:
  /// **'This backup contains {newCount} new records and {duplicateCount} records already stored locally.'**
  String restorePreviewText(int newCount, int duplicateCount);

  /// Merge explanation
  ///
  /// In en, this message translates to:
  /// **'Safe Merge Policy: Existing financial records will NOT be overwritten or deleted. Duplicates will be safely skipped.'**
  String get restoreMergeNotice;

  /// Restore success message
  ///
  /// In en, this message translates to:
  /// **'Restored successfully: {inserted} records added, {skipped} duplicate records skipped.'**
  String restoreSuccess(int inserted, int skipped);

  /// Audit trail menu item
  ///
  /// In en, this message translates to:
  /// **'Audit Trail Log'**
  String get auditLogs;

  /// Audit trail screen title
  ///
  /// In en, this message translates to:
  /// **'System Audit Trail'**
  String get auditLogsTitle;

  /// Empty audit events state
  ///
  /// In en, this message translates to:
  /// **'No audit events logged yet.'**
  String get noAuditEvents;

  /// Cancel button
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// Confirm button
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// Generic save button
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// Generic loading state
  ///
  /// In en, this message translates to:
  /// **'Loading data...'**
  String get loading;

  /// Generic error message
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String error(String error);

  /// Retry button
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// Required validation error
  ///
  /// In en, this message translates to:
  /// **'This field is required'**
  String get requiredField;

  /// Invalid amount error
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid whole rupee amount'**
  String get invalidAmount;

  /// Invalid quantity error
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid positive number'**
  String get invalidNumber;

  /// Account section title in settings
  ///
  /// In en, this message translates to:
  /// **'Account & Sync Session'**
  String get accountSection;

  /// Session signed in text
  ///
  /// In en, this message translates to:
  /// **'Signed in as {email}'**
  String signedInAs(String email);

  /// Guest mode title
  ///
  /// In en, this message translates to:
  /// **'Offline / Guest Mode'**
  String get guestMode;

  /// Guest mode explanatory text
  ///
  /// In en, this message translates to:
  /// **'All records are stored locally on this device.'**
  String get guestModeSubtitle;

  /// Sign in button
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get signIn;

  /// Sign up button
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get signUp;

  /// Sign out button
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get signOut;

  /// Sign out confirmation title
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get signOutConfirmTitle;

  /// Sign out confirmation text
  ///
  /// In en, this message translates to:
  /// **'Signing out will not delete your local records or change your local household.'**
  String get signOutConfirmMessage;

  /// Email input field label
  ///
  /// In en, this message translates to:
  /// **'Email Address'**
  String get email;

  /// Password input field label
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// Confirm password input field label
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get confirmPassword;

  /// Google sign in button
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google'**
  String get signInWithGoogle;

  /// Continue without signing in button
  ///
  /// In en, this message translates to:
  /// **'Continue Offline'**
  String get continueOffline;

  /// Link to registration
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account? Sign Up'**
  String get dontHaveAccount;

  /// Link to login
  ///
  /// In en, this message translates to:
  /// **'Already have an account? Sign In'**
  String get alreadyHaveAccount;

  /// Password mismatch error
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get passwordsDoNotMatch;

  /// Password too short error
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 6 characters'**
  String get passwordTooShort;

  /// Invalid email error
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email address'**
  String get invalidEmail;

  /// Sign in success message
  ///
  /// In en, this message translates to:
  /// **'Signed in successfully'**
  String get signInSuccess;

  /// Sign up success message
  ///
  /// In en, this message translates to:
  /// **'Account created successfully'**
  String get signUpSuccess;

  /// Sign out success message
  ///
  /// In en, this message translates to:
  /// **'Signed out successfully'**
  String get signOutSuccess;

  /// Link household section header
  ///
  /// In en, this message translates to:
  /// **'Link Household to Cloud'**
  String get linkHousehold;

  /// Link household description
  ///
  /// In en, this message translates to:
  /// **'Link this local household to your Firebase account to enable multi-device sync and cloud backup.'**
  String get linkHouseholdSubtitle;

  /// Link household button label
  ///
  /// In en, this message translates to:
  /// **'Link to My Account'**
  String get linkHouseholdAction;

  /// Link household dialog title
  ///
  /// In en, this message translates to:
  /// **'Link Household to Cloud'**
  String get linkHouseholdConfirmTitle;

  /// Link household confirmation message
  ///
  /// In en, this message translates to:
  /// **'This will link this household to your account ({email}). All local records will be registered under your identity for cloud synchronization. This action is recorded in the audit log.\n\nType LINK to confirm:'**
  String linkHouseholdConfirmMessage(String email);

  /// Type LINK input hint
  ///
  /// In en, this message translates to:
  /// **'Type LINK to confirm'**
  String get typeLinkToConfirm;

  /// Link household success message
  ///
  /// In en, this message translates to:
  /// **'Household linked to your account successfully.'**
  String get linkHouseholdSuccess;

  /// Status badge when household is linked
  ///
  /// In en, this message translates to:
  /// **'Linked to Cloud (Owner)'**
  String get householdLinkedBadge;

  /// Cloud synchronization section header
  ///
  /// In en, this message translates to:
  /// **'Cloud Synchronization'**
  String get cloudSyncSection;

  /// Manual sync button label
  ///
  /// In en, this message translates to:
  /// **'Sync Now'**
  String get syncNow;

  /// Sync in progress message
  ///
  /// In en, this message translates to:
  /// **'Synchronizing with cloud...'**
  String get syncing;

  /// Sync success message
  ///
  /// In en, this message translates to:
  /// **'Synced successfully ({count} records pushed).'**
  String syncSuccess(int count);

  /// Pending changes count indicator
  ///
  /// In en, this message translates to:
  /// **'{count} changes pending cloud upload'**
  String pendingChangesCount(int count);

  /// All records up to date indicator
  ///
  /// In en, this message translates to:
  /// **'All records synced with cloud.'**
  String get syncAllUpToDate;

  /// Bottom navigation label for work types
  ///
  /// In en, this message translates to:
  /// **'Work Types'**
  String get workTypes;

  /// Total earnings for a month in the work ledger
  ///
  /// In en, this message translates to:
  /// **'Monthly Total'**
  String get monthlyTotal;

  /// Number of work records
  ///
  /// In en, this message translates to:
  /// **'{count} records'**
  String recordsCount(int count);

  /// Number of days worked
  ///
  /// In en, this message translates to:
  /// **'{days} days'**
  String daysWorked(String days);

  /// Title for work record details bottom sheet
  ///
  /// In en, this message translates to:
  /// **'Work Record Details'**
  String get workRecordDetails;

  /// Task label
  ///
  /// In en, this message translates to:
  /// **'Task'**
  String get task;

  /// Warning banner on worker details when balance has pending conflicts
  ///
  /// In en, this message translates to:
  /// **'Balance uncertain — unresolved sync conflicts exist. Conflicted entries are excluded until resolved.'**
  String get balanceConflictWarning;

  /// Conflict count badge/chip
  ///
  /// In en, this message translates to:
  /// **'Conflicts Pending ({count})'**
  String conflictsPending(int count);

  /// Subtitle or description for conflicts requiring attention
  ///
  /// In en, this message translates to:
  /// **'Sync conflicts require manual resolution.'**
  String get conflictsRequireAttention;

  /// Title for conflict resolution screen
  ///
  /// In en, this message translates to:
  /// **'Conflict Resolution'**
  String get conflictResolution;

  /// Empty state title when no conflicts exist
  ///
  /// In en, this message translates to:
  /// **'No Pending Conflicts'**
  String get noConflictsPending;

  /// Empty state description when no conflicts exist
  ///
  /// In en, this message translates to:
  /// **'All financial records and settings are fully reconciled across your devices.'**
  String get noConflictsDescription;

  /// Button to resolve conflict
  ///
  /// In en, this message translates to:
  /// **'Resolve Conflict'**
  String get resolveConflict;

  /// Button to review conflicts
  ///
  /// In en, this message translates to:
  /// **'Review Conflicts'**
  String get reviewConflicts;

  /// Label for local version of conflicted record
  ///
  /// In en, this message translates to:
  /// **'This Phone'**
  String get thisDevice;

  /// Label for remote version of conflicted record
  ///
  /// In en, this message translates to:
  /// **'Cloud / Other Phone'**
  String get cloudVersion;

  /// Action to keep local version
  ///
  /// In en, this message translates to:
  /// **'Keep This Phone\'s Version'**
  String get keepThisVersion;

  /// Action to apply remote cloud version
  ///
  /// In en, this message translates to:
  /// **'Apply Cloud Version'**
  String get applyCloudVersion;

  /// Message after resolving conflict
  ///
  /// In en, this message translates to:
  /// **'Conflict resolved successfully.'**
  String get conflictResolved;

  /// Dialog title for confirming conflict resolution choice
  ///
  /// In en, this message translates to:
  /// **'Confirm Choice'**
  String get confirmResolutionTitle;

  /// Dialog message for confirming conflict resolution choice
  ///
  /// In en, this message translates to:
  /// **'Are you sure? This choice will be logged in the audit trail and synced across devices.'**
  String get confirmResolutionMessage;

  /// Title when cloud household is found for user
  ///
  /// In en, this message translates to:
  /// **'Cloud Household Available'**
  String get cloudHouseholdFoundTitle;

  /// Subtitle when cloud household is found
  ///
  /// In en, this message translates to:
  /// **'Found \'{name}\' linked to your Google account.'**
  String cloudHouseholdFoundSubtitle(String name);

  /// Button to connect to existing cloud household
  ///
  /// In en, this message translates to:
  /// **'Connect & Download Data'**
  String get connectAndSync;

  /// Dialog title for connecting to cloud household
  ///
  /// In en, this message translates to:
  /// **'Connect to {name}?'**
  String connectHouseholdConfirmTitle(String name);

  /// Dialog message for connecting to cloud household
  ///
  /// In en, this message translates to:
  /// **'This phone will download all workers, rates, and transaction history from your shared Google account. Local records will remain safe.'**
  String get connectHouseholdConfirmMessage;

  /// Success message after connecting to cloud household
  ///
  /// In en, this message translates to:
  /// **'Connected to {name} and data downloaded.'**
  String cloudConnectedSuccess(String name);

  /// Action to open worker PDF statement
  ///
  /// In en, this message translates to:
  /// **'Statement (PDF)'**
  String get generateStatement;

  /// Title of worker statement screen
  ///
  /// In en, this message translates to:
  /// **'Worker Statement'**
  String get statementTitle;

  /// All time statement period
  ///
  /// In en, this message translates to:
  /// **'All Time'**
  String get periodAllTime;

  /// Current Bikram Sambat month period
  ///
  /// In en, this message translates to:
  /// **'This Month (BS)'**
  String get periodThisMonth;

  /// Custom date range period
  ///
  /// In en, this message translates to:
  /// **'Custom Period'**
  String get periodCustom;

  /// Startup loading status
  ///
  /// In en, this message translates to:
  /// **'Preparing your ledger...'**
  String get preparingLedger;

  /// Application tagline
  ///
  /// In en, this message translates to:
  /// **'Offline Agricultural Accounting'**
  String get appTagline;

  /// Action to delete work entry
  ///
  /// In en, this message translates to:
  /// **'Delete Work Entry'**
  String get deleteWorkEntry;

  /// Total earnings label
  ///
  /// In en, this message translates to:
  /// **'Total Earnings'**
  String get totalEarnings;

  /// Warning when deleting work entry
  ///
  /// In en, this message translates to:
  /// **'Deleting this entry will remove {amount} from the worker\'s earnings and balance, and update dashboard totals. This action will be recorded in the audit log.'**
  String deleteWorkEntryWarning(String amount);

  /// Work entry deletion success
  ///
  /// In en, this message translates to:
  /// **'Work entry deleted successfully.'**
  String get deleteWorkEntrySuccess;

  /// Action to archive worker
  ///
  /// In en, this message translates to:
  /// **'Archive Worker'**
  String get archiveWorker;

  /// Confirmation prompt for archiving worker
  ///
  /// In en, this message translates to:
  /// **'Archive \"{name}\"? The worker will be hidden from active lists and attendance forms. All work records, payments, and balance history will be preserved. You can restore them anytime from the Archived list.'**
  String archiveWorkerPrompt(String name);

  /// Action to unarchive worker
  ///
  /// In en, this message translates to:
  /// **'Restore Worker'**
  String get restoreWorker;

  /// Worker unarchived success
  ///
  /// In en, this message translates to:
  /// **'Worker restored to active list.'**
  String get restoreWorkerSuccess;

  /// Worker archived success
  ///
  /// In en, this message translates to:
  /// **'Worker archived successfully.'**
  String get workerArchivedSuccess;

  /// Action to permanently delete worker
  ///
  /// In en, this message translates to:
  /// **'Permanently Delete Worker'**
  String get deleteWorker;

  /// Title when deletion is blocked
  ///
  /// In en, this message translates to:
  /// **'Permanent Deletion Blocked'**
  String get deleteWorkerPermanentBlocked;

  /// Explanation why worker deletion is blocked
  ///
  /// In en, this message translates to:
  /// **'This worker has existing financial records ({workCount} work entries, {payCount} payments, balance: {balance}). In accordance with financial accounting standards and data integrity rules, workers with financial records cannot be permanently deleted. You can Archive this worker instead to hide them while keeping all records intact.'**
  String deleteWorkerBlockedReason(int workCount, int payCount, String balance);

  /// Alternative option to archive
  ///
  /// In en, this message translates to:
  /// **'Archive Worker Instead'**
  String get archiveWorkerInstead;

  /// Confirmation dialog title for permanent deletion
  ///
  /// In en, this message translates to:
  /// **'Confirm Permanent Deletion'**
  String get deleteWorkerConfirmTitle;

  /// Confirmation warning for permanent deletion
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to permanently delete \"{name}\"? This worker has 0 financial records and will be completely deleted from this device and the cloud. This action CANNOT be undone.'**
  String deleteWorkerConfirmWarning(String name);

  /// Title for owner re-auth
  ///
  /// In en, this message translates to:
  /// **'Account Owner Verification'**
  String get reauthOwnerTitle;

  /// Prompt for re-authentication
  ///
  /// In en, this message translates to:
  /// **'To authorize this permanent deletion, verify your account ownership.'**
  String get reauthOwnerPrompt;

  /// Button to verify with Google
  ///
  /// In en, this message translates to:
  /// **'Verify with Google'**
  String get reauthWithGoogle;

  /// Button to verify with Password
  ///
  /// In en, this message translates to:
  /// **'Verify with Password'**
  String get reauthWithPassword;

  /// Prompt for password
  ///
  /// In en, this message translates to:
  /// **'Enter your account password to authorize deletion:'**
  String get enterPasswordPrompt;

  /// Prompt to type DELETE
  ///
  /// In en, this message translates to:
  /// **'Type DELETE to confirm:'**
  String get typeDeleteToConfirm;

  /// Success message for worker deletion
  ///
  /// In en, this message translates to:
  /// **'Worker permanently deleted.'**
  String get workerDeletedSuccess;

  /// Badge for archived worker
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get archivedBadge;

  /// Tab for active workers
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get activeTab;

  /// Tab for archived workers
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get archivedTab;

  /// Empty state for archived workers
  ///
  /// In en, this message translates to:
  /// **'No archived workers'**
  String get noArchivedWorkers;

  /// Banner message on archived worker profile
  ///
  /// In en, this message translates to:
  /// **'This worker is archived and hidden from active lists.'**
  String get archivedWorkerBanner;

  /// Daily reminders section title
  ///
  /// In en, this message translates to:
  /// **'Daily Work Reminders'**
  String get dailyReminders;

  /// Daily reminders description
  ///
  /// In en, this message translates to:
  /// **'Receive daily reminders at 5:00 PM and 8:00 PM to record work entries.'**
  String get dailyRemindersSubtitle;

  /// Reminders active status text
  ///
  /// In en, this message translates to:
  /// **'Reminders active: 5:00 PM & 8:00 PM daily'**
  String get remindersEnabledNotice;

  /// Reminders disabled status text
  ///
  /// In en, this message translates to:
  /// **'Reminders are turned off'**
  String get remindersDisabledNotice;

  /// Produce management bottom nav label
  ///
  /// In en, this message translates to:
  /// **'Produce'**
  String get produce;

  /// Produce dashboard title
  ///
  /// In en, this message translates to:
  /// **'Produce Dashboard'**
  String get produceDashboard;

  /// Merchants label
  ///
  /// In en, this message translates to:
  /// **'Merchants'**
  String get merchants;

  /// Monthly records label
  ///
  /// In en, this message translates to:
  /// **'Monthly Records'**
  String get monthlyRecords;

  /// Settlement label
  ///
  /// In en, this message translates to:
  /// **'Settlement'**
  String get settlement;

  /// Add merchant button
  ///
  /// In en, this message translates to:
  /// **'Add Merchant'**
  String get addMerchant;

  /// Edit merchant button
  ///
  /// In en, this message translates to:
  /// **'Edit Merchant'**
  String get editMerchant;

  /// Merchant name field label
  ///
  /// In en, this message translates to:
  /// **'Merchant Name'**
  String get merchantName;

  /// Validation error for merchant name
  ///
  /// In en, this message translates to:
  /// **'Merchant name is required'**
  String get merchantNameRequired;

  /// Deliveries label
  ///
  /// In en, this message translates to:
  /// **'Deliveries'**
  String get deliveries;

  /// Record delivery button
  ///
  /// In en, this message translates to:
  /// **'Record Delivery'**
  String get recordDelivery;

  /// Delivery date field label
  ///
  /// In en, this message translates to:
  /// **'Delivery Date'**
  String get deliveryDate;

  /// Add product button
  ///
  /// In en, this message translates to:
  /// **'Add Product'**
  String get addProduct;

  /// Product name field label
  ///
  /// In en, this message translates to:
  /// **'Product Name'**
  String get productName;

  /// Quantity field label
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get quantity;

  /// Unit field label
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get unit;

  /// Unsettled produce label
  ///
  /// In en, this message translates to:
  /// **'Unsettled Produce'**
  String get unsettledProduce;

  /// Reconcile quantity button
  ///
  /// In en, this message translates to:
  /// **'Reconcile Quantity'**
  String get reconcileQuantity;

  /// Reconciled period field label
  ///
  /// In en, this message translates to:
  /// **'Reconciled Period'**
  String get reconciledPeriod;

  /// Agreed total amount field label
  ///
  /// In en, this message translates to:
  /// **'Agreed Total Amount (NPR)'**
  String get agreedAmount;

  /// Amount received today field label
  ///
  /// In en, this message translates to:
  /// **'Amount Received Today (NPR)'**
  String get amountReceivedToday;

  /// Remaining balance label
  ///
  /// In en, this message translates to:
  /// **'Remaining Balance'**
  String get remainingAmount;

  /// Unpaid status
  ///
  /// In en, this message translates to:
  /// **'Unpaid'**
  String get statusUnpaid;

  /// Partially paid status
  ///
  /// In en, this message translates to:
  /// **'Partially Paid'**
  String get statusPartial;

  /// Fully paid status
  ///
  /// In en, this message translates to:
  /// **'Fully Paid'**
  String get statusPaid;

  /// Outstanding produce report title
  ///
  /// In en, this message translates to:
  /// **'Outstanding Produce Report'**
  String get outstandingProduceReport;

  /// Outstanding payment report title
  ///
  /// In en, this message translates to:
  /// **'Outstanding Payment Report'**
  String get outstandingPaymentReport;

  /// Settlement receipt title
  ///
  /// In en, this message translates to:
  /// **'Settlement Receipt'**
  String get settlementReceipt;

  /// All-time report title
  ///
  /// In en, this message translates to:
  /// **'All-Time Produce Report'**
  String get allTimeReport;

  /// Yearly income summary title
  ///
  /// In en, this message translates to:
  /// **'Yearly Income Summary'**
  String get yearlyIncomeSummary;

  /// Empty state for merchants
  ///
  /// In en, this message translates to:
  /// **'No merchants found'**
  String get noMerchantsFound;

  /// Empty state for deliveries
  ///
  /// In en, this message translates to:
  /// **'No deliveries found'**
  String get noDeliveriesFound;

  /// Empty state for settlements
  ///
  /// In en, this message translates to:
  /// **'No settlements found'**
  String get noSettlementsFound;

  /// Settle selected items button
  ///
  /// In en, this message translates to:
  /// **'Settle Selected Items'**
  String get settleSelected;

  /// Select items prompt
  ///
  /// In en, this message translates to:
  /// **'Select items to reconcile'**
  String get selectItemsToSettle;

  /// Custom unit label
  ///
  /// In en, this message translates to:
  /// **'Custom Unit'**
  String get customUnit;

  /// Notes field label
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notes;

  /// Search placeholder in work type picker
  ///
  /// In en, this message translates to:
  /// **'Search work types...'**
  String get searchWorkTypes;

  /// Empty state when work type search has no results
  ///
  /// In en, this message translates to:
  /// **'No matching work types found.'**
  String get noWorkTypesFound;

  /// Empty state when no work types exist
  ///
  /// In en, this message translates to:
  /// **'No work types added yet.'**
  String get noWorkTypesYet;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ne'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ne':
      return AppLocalizationsNe();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
