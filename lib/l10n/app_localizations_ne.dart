// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Nepali (`ne`).
class AppLocalizationsNe extends AppLocalizations {
  AppLocalizationsNe([String locale = 'ne']) : super(locale);

  @override
  String get appTitle => 'डिजिटल खेताला हिसाब-किताब';

  @override
  String get dashboard => 'ड्यासबोर्ड';

  @override
  String get workers => 'कामदारहरू';

  @override
  String get workEntries => 'काम प्रविष्टि';

  @override
  String get payments => 'भुक्तानी';

  @override
  String get reports => 'प्रतिवेदन';

  @override
  String get adminPanel => 'प्रशासन प्यानल';

  @override
  String get balance => 'ब्यालेन्स';

  @override
  String balanceOwedToWorker(String amount) {
    return 'रू $amount कामदारलाई बाँकी';
  }

  @override
  String get balanceSettled => 'खाता मिलाइयो';

  @override
  String balanceAdvance(String amount) {
    return 'रू $amount अग्रिम भुक्तान गरिएको';
  }

  @override
  String get syncAllSynced => 'सबै सिंक भयो';

  @override
  String syncPending(int count) {
    return '$count रेकर्ड सिंक हुन बाँकी';
  }

  @override
  String get syncError => 'सिंक त्रुटि — विवरणका लागि थिच्नुहोस्';

  @override
  String get syncQuotaExceeded =>
      'क्लाउड सिंक अस्थायी रूपमा अनुपलब्ध। रेकर्डहरू स्थानीय रूपमा सुरक्षित।';

  @override
  String get syncConflicts => 'द्वन्द्वहरू ध्यान दिन आवश्यक';

  @override
  String get exportData => 'डेटा निर्यात / ब्याकअप';

  @override
  String get importData => 'ब्याकअपबाट आयात / पुनर्स्थापना';

  @override
  String lastExport(String timestamp) {
    return 'अन्तिम निर्यात: $timestamp';
  }

  @override
  String get noExportWarning =>
      'पछिल्लो ७ दिनमा कुनै ब्याकअप निर्यात गरिएको छैन। अहिले नै डेटा निर्यात गर्नुहोस्।';

  @override
  String confirmTypeToConfirm(String word) {
    return 'पुष्टि गर्न $word टाइप गर्नुहोस्';
  }

  @override
  String get errorChecksumMismatch =>
      'ब्याकअप फाइल बिग्रिएको छ (चेकसम मेल खाँदैन)। यो फाइलबाट पुनर्स्थापना नगर्नुहोस्।';

  @override
  String errorImportValidation(String reason) {
    return 'आयात असफल: $reason';
  }

  @override
  String get pdfReadOnlyNotice =>
      'यो PDF उत्पन्न गर्दा खाता भुक्तान वा मिलाइएको चिह्नित हुँदैन।';

  @override
  String get activeWorkers => 'सक्रिय कामदारहरू';

  @override
  String get totalOwed => 'कामदारलाई तिर्न बाँकी कुल रकम';

  @override
  String get totalAdvances => 'कुल पेश्की / अग्रिम भुक्तानी';

  @override
  String get quickActions => 'द्रुत कार्यहरू';

  @override
  String get addWorker => 'कामदार थप्नुहोस्';

  @override
  String get recordWork => 'काम रेकर्ड गर्नुहोस्';

  @override
  String get recordPayment => 'भुक्तानी रेकर्ड गर्नुहोस्';

  @override
  String get recentActivity => 'हालको गतिविधि';

  @override
  String get noRecentActivity => 'अहिलेसम्म कुनै गतिविधि रेकर्ड भएको छैन।';

  @override
  String get viewAll => 'सबै हेर्नुहोस्';

  @override
  String get searchWorkers => 'कामदारको नामबाट खोज्नुहोस्...';

  @override
  String get noWorkersFound => 'खोजी अनुसार कुनै कामदार भेटिएन।';

  @override
  String get noWorkersYet => 'अहिलेसम्म कुनै कामदार दर्ता गरिएको छैन।';

  @override
  String get addFirstWorker => 'सुरु गर्न तल थिचेर पहिलो कामदार थप्नुहोस्।';

  @override
  String get workerName => 'कामदारको नाम';

  @override
  String get phoneOptional => 'फोन नम्बर (वैकल्पिक)';

  @override
  String get openingBalance => 'सुरुवाती ब्यालेन्स (पूरा रुपैयाँमा)';

  @override
  String get openingBalanceHint =>
      'अघिल्लो खाता ब्यालेन्स प्रविष्टि गर्नुहोस् (छैन भने ०)';

  @override
  String get openingBalanceType => 'सुरुवाती ब्यालेन्सको प्रकार';

  @override
  String get owedToWorker => 'कामदारलाई तिर्न बाँकी';

  @override
  String get advancePaid => 'पेश्की / अग्रिम भुक्तान गरिएको';

  @override
  String get isActive => 'सक्रिय खाता';

  @override
  String get editWorker => 'कामदार सम्पादन';

  @override
  String get workerDetails => 'कामदारको विवरण';

  @override
  String get workHistory => 'कामको विवरण';

  @override
  String get paymentHistory => 'भुक्तानी विवरण';

  @override
  String get noWorkRecords => 'यो कामदारको कुनै काम रेकर्ड गरिएको छैन।';

  @override
  String get noPaymentRecords => 'यो कामदारको कुनै भुक्तानी रेकर्ड गरिएको छैन।';

  @override
  String get saveWorker => 'कामदार सुरक्षित गर्नुहोस्';

  @override
  String get workerSaved => 'कामदार सफलतापूर्वक सुरक्षित भयो।';

  @override
  String get workTypesTitle => 'कामको प्रकार र दरहरू';

  @override
  String get addWorkType => 'कामको प्रकार थप्नुहोस्';

  @override
  String get editWorkType => 'कामको प्रकार सम्पादन';

  @override
  String get nameEnglish => 'नाम (अंग्रेजी)';

  @override
  String get nameNepali => 'नाम (नेपाली)';

  @override
  String get defaultRate => 'पूर्वनिर्धारित दर (रू प्रति एकाइ)';

  @override
  String get unitEnglish => 'एकाइ (अंग्रेजी, जस्तै day, kg)';

  @override
  String get unitNepali => 'एकाइ (नेपाली, जस्तै दिन, किलो)';

  @override
  String get saveWorkType => 'कामको प्रकार सुरक्षित गर्नुहोस्';

  @override
  String get workTypeSaved => 'कामको प्रकार सुरक्षित भयो।';

  @override
  String get rateOverrides => 'विशेष दरहरू';

  @override
  String get addRateOverride => 'विशेष दर थप्नुहोस्';

  @override
  String get overrideRate => 'विशेष दर (रू प्रति एकाइ)';

  @override
  String get effectiveFrom => 'लागू हुने मिति';

  @override
  String get effectiveTo => 'अन्त्य हुने मिति (वैकल्पिक)';

  @override
  String get noOverrides => 'कुनै विशेष दर तोकिएको छैन।';

  @override
  String get saveRateOverride => 'विशेष दर सुरक्षित गर्नुहोस्';

  @override
  String get rateOverrideSaved => 'विशेष दर सुरक्षित भयो।';

  @override
  String get recordWorkTitle => 'काम प्रविष्टि';

  @override
  String get selectWorker => 'कामदार चयन गर्नुहोस्';

  @override
  String get selectWorkType => 'कामको प्रकार चयन गर्नुहोस्';

  @override
  String get workDate => 'काम गरेको मिति';

  @override
  String get attendanceType => 'हाजिरी प्रकार';

  @override
  String get fullDay => 'पूरा दिन (Full Day)';

  @override
  String get partialDay => 'आंशिक दिन (Partial Day)';

  @override
  String get manualAttendance => 'म्यानुअल (Manual)';

  @override
  String get workAmount => 'कामको परिमाण / एकाइ';

  @override
  String get workAmountHint => 'जस्तै १, १.५, ०.५';

  @override
  String get applicableRate => 'लागू हुने दर';

  @override
  String get customOverrideApplied => 'कामदारको विशेष दर लागू भएको छ';

  @override
  String get manualEarningsToggle => 'म्यानुअल ज्याला प्रविष्टि';

  @override
  String get manualEarningsAmount => 'म्यानुअल ज्याला (पूरा रुपैयाँमा)';

  @override
  String get earningsPreview => 'ज्याला पूर्वावलोकन';

  @override
  String get notesOptional => 'कैफियत (वैकल्पिक)';

  @override
  String get saveWorkEntry => 'काम रेकर्ड सुरक्षित गर्नुहोस्';

  @override
  String get workEntrySaved => 'काम सफलतापूर्वक रेकर्ड गरियो।';

  @override
  String get recordPaymentTitle => 'भुक्तानी प्रविष्टि';

  @override
  String get paymentDate => 'भुक्तानी मिति';

  @override
  String get paymentType => 'भुक्तानीको प्रकार';

  @override
  String get regularPayment => 'नियमित भुक्तानी';

  @override
  String get advancePayment => 'पेश्की (Advance)';

  @override
  String get excessRecovery => 'बढी रकम फिर्ता (Recovery)';

  @override
  String get paymentAmount => 'भुक्तानी रकम (पूरा रुपैयाँमा)';

  @override
  String get paymentAmountHint => 'जस्तै ५००, १०००';

  @override
  String get savePayment => 'भुक्तानी सुरक्षित गर्नुहोस्';

  @override
  String get paymentSaved => 'भुक्तानी सफलतापूर्वक रेकर्ड गरियो।';

  @override
  String get transactions => 'कारोबार';

  @override
  String get transactionHistory => 'कारोबार इतिहास';

  @override
  String get filterAll => 'सबै';

  @override
  String get filterWork => 'काम मात्र';

  @override
  String get filterPayments => 'भुक्तानी मात्र';

  @override
  String get statusActive => 'सक्रिय';

  @override
  String get statusVoided => 'रद्द गरिएको';

  @override
  String get statusCorrected => 'सच्याइएको';

  @override
  String get voidEntry => 'प्रविष्टि रद्द गर्नुहोस्';

  @override
  String get voidReason => 'रद्द गर्नुको कारण (अनिवार्य)';

  @override
  String get voidReasonHint => 'जस्तै दोहोरिएको प्रविष्टि, गलत कामदार छनोट';

  @override
  String get confirmVoid => 'रद्द गर्न पुष्टि गर्नुहोस्';

  @override
  String get entryVoided => 'प्रविष्टि रद्द गरियो।';

  @override
  String get correctEntry => 'प्रविष्टि सच्याउनुहोस्';

  @override
  String get entryCorrected => 'प्रविष्टि सच्याइयो।';

  @override
  String get noTransactions => 'कुनै कारोबार भेटिएन।';

  @override
  String get settings => 'सेटिङ';

  @override
  String get language => 'भाषा / Language';

  @override
  String get theme => 'थिम (Theme)';

  @override
  String get themeSystem => 'प्रणाली अनुसार';

  @override
  String get themeLight => 'उज्यालो (Light)';

  @override
  String get themeDark => 'अँध्यारो (Dark)';

  @override
  String get householdInfo => 'खेत / घरपरिवार विवरण';

  @override
  String get backupSection => 'अफलाइन ब्याकअप र पुनर्स्थापना';

  @override
  String get exportBackup => 'ब्याकअप फाइल निर्यात गर्नुहोस् (JSON)';

  @override
  String get exportSubtitle =>
      'SHA-256 सुरक्षित इन्क्रिप्टेड ब्याकअप फाइल सुरक्षित गर्नुहोस्।';

  @override
  String get restoreBackup => 'ब्याकअपबाट पुनर्स्थापना / आयात गर्नुहोस्';

  @override
  String get restoreSubtitle =>
      'अघिल्लो ब्याकअपबाट स्थानीय डाटाबेसमा रेकर्डहरू थप्नुहोस्।';

  @override
  String backupExportSuccess(String filename) {
    return 'ब्याकअप सफलतापूर्वक निर्यात भयो: $filename';
  }

  @override
  String get restorePreviewTitle => 'ब्याकअप पुनर्स्थापना पुष्टि';

  @override
  String restorePreviewText(int newCount, int duplicateCount) {
    return 'यो ब्याकअपमा $newCount नयाँ रेकर्ड र $duplicateCount पहिले नै रहेका रेकर्डहरू छन्।';
  }

  @override
  String get restoreMergeNotice =>
      'सुरक्षित नीति: अवस्थित वित्तीय रेकर्डहरू मेटाइने वा परिवर्तन गरिने छैन। दोहोरिएका रेकर्डहरू सुरक्षित रूपमा छाडिनेछन्।';

  @override
  String restoreSuccess(int inserted, int skipped) {
    return 'सफलतापूर्वक पुनर्स्थापना भयो: $inserted रेकर्ड थपियो, $skipped दोहोरिएको रेकर्ड छाडियो।';
  }

  @override
  String get auditLogs => 'प्रणाली अडिट लग';

  @override
  String get auditLogsTitle => 'प्रणाली अडिट लग';

  @override
  String get noAuditEvents => 'कुनै अडिट घटना लग गरिएको छैन।';

  @override
  String get cancel => 'रद्द गर्नुहोस्';

  @override
  String get confirm => 'पुष्टि गर्नुहोस्';

  @override
  String get save => 'सुरक्षित गर्नुहोस्';

  @override
  String get loading => 'लोड हुँदैछ...';

  @override
  String error(String error) {
    return 'त्रुटि: $error';
  }

  @override
  String get retry => 'पुन: प्रयास गर्नुहोस्';

  @override
  String get requiredField => 'यो विवरण अनिवार्य छ';

  @override
  String get invalidAmount =>
      'कृपया पूरा रुपैयाँको मान्य रकम प्रविष्टि गर्नुहोस्';

  @override
  String get invalidNumber =>
      'कृपया मान्य सकारात्मक संख्या प्रविष्टि गर्नुहोस्';

  @override
  String get accountSection => 'खाता र सिङ्क सत्र';

  @override
  String signedInAs(String email) {
    return '$email को रूपमा लगइन गरिएको छ';
  }

  @override
  String get guestMode => 'अफलाइन / अतिथि मोड';

  @override
  String get guestModeSubtitle =>
      'सबै रेकर्डहरू यसै यन्त्रमा स्थानीय रूपमा सुरक्षित छन्।';

  @override
  String get signIn => 'साइन इन गर्नुहोस्';

  @override
  String get signUp => 'खाता खोल्नुहोस्';

  @override
  String get signOut => 'साइन आउट गर्नुहोस्';

  @override
  String get signOutConfirmTitle => 'साइन आउट पुष्टि';

  @override
  String get signOutConfirmMessage =>
      'साइन आउट गर्दा तपाईंको स्थानीय रेकर्ड वा खेत विवरण मेटिने छैन।';

  @override
  String get email => 'इमेल ठेगाना';

  @override
  String get password => 'पासवर्ड';

  @override
  String get confirmPassword => 'पासवर्ड पुष्टि गर्नुहोस्';

  @override
  String get signInWithGoogle => 'Google बाट साइन इन गर्नुहोस्';

  @override
  String get continueOffline => 'अफलाइन जारी राख्नुहोस्';

  @override
  String get dontHaveAccount => 'खाता छैन? दर्ता गर्नुहोस्';

  @override
  String get alreadyHaveAccount => 'पहिले नै खाता छ? साइन इन गर्नुहोस्';

  @override
  String get passwordsDoNotMatch => 'पासवर्ड मिलेन';

  @override
  String get passwordTooShort => 'पासवर्ड कम्तिमा ६ अक्षरको हुनुपर्छ';

  @override
  String get invalidEmail => 'कृपया मान्य इमेल प्रविष्टि गर्नुहोस्';

  @override
  String get signInSuccess => 'सफलतापूर्वक साइन इन भयो';

  @override
  String get signUpSuccess => 'खाता सफलतापूर्वक सिर्जना भयो';

  @override
  String get signOutSuccess => 'सफलतापूर्वक साइन आउट भयो';

  @override
  String get linkHousehold => 'क्लाउडमा घर/खेत लिङ्क गर्नुहोस्';

  @override
  String get linkHouseholdSubtitle =>
      'क्लाउड ब्याकअप र सिङ्क सक्षम गर्न यो स्थानीय खाता आफ्नो Firebase खातासँग जोड्नुहोस्।';

  @override
  String get linkHouseholdAction => 'मेरो खातामा लिङ्क गर्नुहोस्';

  @override
  String get linkHouseholdConfirmTitle => 'खातामा घर/खेत लिङ्क गर्ने पुष्टि';

  @override
  String linkHouseholdConfirmMessage(String email) {
    return 'यसले यो स्थानीय घर/खेतलाई तपाईंको खाता ($email) सँग जोड्नेछ। सबै स्थानीय रेकर्डहरू तपाईंको पहिचानमा दर्ता हुनेछन्। यो कार्य अडिट लगमा सुरक्षित हुनेछ।\n\nपुष्टि गर्न LINK टाइप गर्नुहोस्:';
  }

  @override
  String get typeLinkToConfirm => 'पुष्टि गर्न LINK टाइप गर्नुहोस्';

  @override
  String get linkHouseholdSuccess => 'घर/खेत सफलतापूर्वक खातामा लिङ्क गरियो।';

  @override
  String get householdLinkedBadge => 'क्लाउडमा जोडिएको छ (मालिक)';

  @override
  String get cloudSyncSection => 'क्लाउड सिङ्क्रोनाइजेसन';

  @override
  String get syncNow => 'अहिले सिङ्क गर्नुहोस्';

  @override
  String get syncing => 'क्लाउडसँग सिङ्क हुँदैछ...';

  @override
  String syncSuccess(int count) {
    return 'सफलतापूर्वक सिङ्क भयो ($count रेकर्ड)।';
  }

  @override
  String pendingChangesCount(int count) {
    return '$count परिवर्तनहरू क्लाउडमा अपलोड हुन बाँकी';
  }

  @override
  String get syncAllUpToDate => 'सबै रेकर्डहरू क्लाउडसँग अद्यावधिक छन्।';

  @override
  String get workTypes => 'काम प्रकार';

  @override
  String get monthlyTotal => 'महिनाको जम्मा';

  @override
  String recordsCount(int count) {
    return '$count रेकर्ड';
  }

  @override
  String daysWorked(String days) {
    return '$days दिन';
  }

  @override
  String get workRecordDetails => 'कामको विवरण';

  @override
  String get task => 'कामको प्रकार';

  @override
  String get balanceConflictWarning =>
      'बाँकी हिसाब अनिश्चित छ — सिङ्क विवादहरू समाधान हुन बाँकी छन्। समाधान नभएसम्म विवादित प्रविष्टिहरू हिसाबबाट हटाइएका छन्।';

  @override
  String conflictsPending(int count) {
    return 'विवादहरू बाँकी ($count)';
  }

  @override
  String get conflictsRequireAttention =>
      'सिङ्क विवादहरूलाई म्यानुअल रूपमा समाधान गर्नुपर्छ।';

  @override
  String get conflictResolution => 'द्वन्द्व समाधान';

  @override
  String get noConflictsPending => 'कुनै द्वन्द्व बाँकी छैन';

  @override
  String get noConflictsDescription =>
      'सबै आर्थिक विवरण तथा सेटिङहरू यन्त्रहरू बीच पूर्ण रूपमा मिलेका छन्।';

  @override
  String get resolveConflict => 'द्वन्द्व समाधान गर्नुहोस्';

  @override
  String get reviewConflicts => 'द्वन्द्वहरू हेर्नुहोस्';

  @override
  String get thisDevice => 'यो फोन';

  @override
  String get cloudVersion => 'क्लाउड / अर्को फोन';

  @override
  String get keepThisVersion => 'यो फोनको विवरण राख्नुहोस्';

  @override
  String get applyCloudVersion => 'क्लाउडको विवरण लागू गर्नुहोस्';

  @override
  String get conflictResolved => 'द्वन्द्व सफलतापूर्वक समाधान भयो।';

  @override
  String get confirmResolutionTitle => 'निर्णय पुष्टि गर्नुहोस्';

  @override
  String get confirmResolutionMessage =>
      'के तपाईं निश्चित हुनुहुन्छ? यो निर्णय अडिट लगमा राखिनेछ र सबै यन्त्रहरूमा सिङ्क हुनेछ।';

  @override
  String get cloudHouseholdFoundTitle => 'क्लाउड खाता फेला पर्यो';

  @override
  String cloudHouseholdFoundSubtitle(String name) {
    return 'तपाईंको गुगल खातामा जोडिएको \'$name\' फेला पर्यो।';
  }

  @override
  String get connectAndSync => 'जोड्नुहोस् र डाटा डाउनलोड गर्नुहोस्';

  @override
  String connectHouseholdConfirmTitle(String name) {
    return '$name सँग जोड्ने?';
  }

  @override
  String get connectHouseholdConfirmMessage =>
      'यो फोनले तपाईंको साझा गुगल खाताबाट सबै कामदार, दर, र हिसाब डाउनलोड गर्नेछ। स्थानीय विवरण सुरक्षित रहनेछ।';

  @override
  String cloudConnectedSuccess(String name) {
    return '$name सँग जोडिएर डाटा डाउनलोड भयो।';
  }

  @override
  String get generateStatement => 'हिसाब विवरण (PDF)';

  @override
  String get statementTitle => 'कामदार हिसाब विवरण';

  @override
  String get periodAllTime => 'सबै समय';

  @override
  String get periodThisMonth => 'यो महिना (वि.सं.)';

  @override
  String get periodCustom => 'छनोट गरिएको अवधि';

  @override
  String get preparingLedger => 'खाता तयार हुँदैछ...';

  @override
  String get appTagline => 'अफलाइन कृषि हिसाब-किताब';

  @override
  String get deleteWorkEntry => 'कामको रेकर्ड मेटाउनुहोस्';

  @override
  String get totalEarnings => 'कुल कमाई';

  @override
  String deleteWorkEntryWarning(String amount) {
    return 'यो रेकर्ड मेटाउनाले कामदारको कुल कमाई र बाँकी हिसाबबाट $amount घट्नेछ र ड्यासबोर्ड हिसाब अद्यावधिक हुनेछ। यो कार्य अडिट लगमा दर्ता हुनेछ।';
  }

  @override
  String get deleteWorkEntrySuccess => 'कामको रेकर्ड सफलतापूर्वक मेटाइयो।';

  @override
  String get archiveWorker => 'कामदार संग्रह गर्नुहोस्';

  @override
  String archiveWorkerPrompt(String name) {
    return '\"$name\" लाई संग्रह (Archive) गर्नुहुन्छ? यो कामदार सक्रिय सूची र हाजिरी फारमबाट लुक्नेछ। सम्पूर्ण काम, भुक्तानी र हिसाब जस्ताको तस्तै सुरक्षित रहनेछ। तपाईंले संग्रहित सूचीबाट जुनसुकै बेला पुनः सक्रिय गर्न सक्नुहुन्छ।';
  }

  @override
  String get restoreWorker => 'पुनः सक्रिय गर्नुहोस्';

  @override
  String get restoreWorkerSuccess => 'कामदारलाई सक्रिय सूचीमा फर्काइयो।';

  @override
  String get workerArchivedSuccess => 'कामदारलाई संग्रह गरियो।';

  @override
  String get deleteWorker => 'कामदार स्थायी रूपमा मेटाउनुहोस्';

  @override
  String get deleteWorkerPermanentBlocked => 'स्थायी मेटाउन निषेध';

  @override
  String deleteWorkerBlockedReason(
    int workCount,
    int payCount,
    String balance,
  ) {
    return 'यो कामदारको आर्थिक रेकर्डहरू रहेका छन् ($workCount काम रेकर्ड, $payCount भुक्तानी, बाँकी: $balance)। वित्तीय शुद्धता र अडिट नियमानुसार आर्थिक कारोबार भएका कामदारलाई मेटाउन मिल्दैन। सम्पूर्ण हिसाब सुरक्षित राख्दै कामदारलाई लुकाउन तपाईंले यसलाई \'संग्रह\' गर्न सक्नुहुन्छ।';
  }

  @override
  String get archiveWorkerInstead => 'बरु कामदार संग्रह गर्नुहोस्';

  @override
  String get deleteWorkerConfirmTitle => 'स्थायी मेटाउने निश्चित गर्नुहोस्';

  @override
  String deleteWorkerConfirmWarning(String name) {
    return 'के तपाईं \"$name\" लाई स्थायी रूपमा मेटाउन निश्चित हुनुहुन्छ? यो कामदारको कुनै आर्थिक कारोबार छैन र यो उपकरण तथा क्लाउडबाट पूर्ण रूपमा मेटिनेछ। यो कार्य उल्टाउन सकिँदैन।';
  }

  @override
  String get reauthOwnerTitle => 'खाताधनी प्रमाणीकरण';

  @override
  String get reauthOwnerPrompt =>
      'स्थायी मेटाउने कार्य अधिकार दिन आफ्नो खाताको प्रमाणीकरण गर्नुहोस्।';

  @override
  String get reauthWithGoogle => 'गुगलबाट प्रमाणित गर्नुहोस्';

  @override
  String get reauthWithPassword => 'पासवर्डबाट प्रमाणित गर्नुहोस्';

  @override
  String get enterPasswordPrompt =>
      'मेटाउन अनुमति दिन आफ्नो खाताको पासवर्ड हाल्नुहोस्:';

  @override
  String get typeDeleteToConfirm => 'निश्चित गर्न DELETE टाइप गर्नुहोस्:';

  @override
  String get workerDeletedSuccess => 'कामदार स्थायी रूपमा मेटाइयो।';

  @override
  String get archivedBadge => 'संग्रहित';

  @override
  String get activeTab => 'सक्रिय';

  @override
  String get archivedTab => 'संग्रहित';

  @override
  String get noArchivedWorkers => 'कुनै संग्रहित कामदार छैनन्';

  @override
  String get archivedWorkerBanner =>
      'यो कामदार संग्रहित छ र सक्रिय सूचीबाट लुकाइएको छ।';

  @override
  String get dailyReminders => 'दैनिक हिसाब सम्झना';

  @override
  String get dailyRemindersSubtitle =>
      'कामदारहरूको काम र हाजिरी विवरण भर्नका लागि दैनिक साँझ ५:०० र रात ८:०० बजे सम्झना प्राप्त गर्नुहोस्।';

  @override
  String get remindersEnabledNotice =>
      'सम्झना सक्रिय छ: दैनिक साँझ ५:०० र रात ८:०० बजे';

  @override
  String get remindersDisabledNotice => 'दैनिक सम्झना बन्द गरिएको छ';

  @override
  String get produce => 'उपज हिसाब';

  @override
  String get produceDashboard => 'उपज हिसाब ड्यासबोर्ड';

  @override
  String get merchants => 'व्यापारीहरू';

  @override
  String get monthlyRecords => 'मासिक रेकर्डहरू';

  @override
  String get settlement => 'हिसाब मिलान';

  @override
  String get addMerchant => 'व्यापारी थप्नुहोस्';

  @override
  String get editMerchant => 'व्यापारी सम्पादन';

  @override
  String get merchantName => 'व्यापारीको नाम';

  @override
  String get merchantNameRequired => 'व्यापारीको नाम अनिवार्य छ';

  @override
  String get deliveries => 'डेलिभरीहरू';

  @override
  String get recordDelivery => 'डेलिभरी दर्ता';

  @override
  String get deliveryDate => 'डेलिभरी मिति';

  @override
  String get addProduct => 'सामान थप्नुहोस्';

  @override
  String get productName => 'सामानको नाम';

  @override
  String get quantity => 'परिमाण';

  @override
  String get unit => 'एकाइ';

  @override
  String get unsettledProduce => 'बाँकी उपज';

  @override
  String get reconcileQuantity => 'परिमाण मिलान';

  @override
  String get reconciledPeriod => 'मिलान गरिएको अवधि';

  @override
  String get agreedAmount => 'सहमति भएको कुल रकम (रु)';

  @override
  String get amountReceivedToday => 'आज प्राप्त रकम (रु)';

  @override
  String get remainingAmount => 'बाँकी रकम';

  @override
  String get statusUnpaid => 'बाँकी';

  @override
  String get statusPartial => 'आंशिक भुक्तानी';

  @override
  String get statusPaid => 'पूर्ण भुक्तानी';

  @override
  String get outstandingProduceReport => 'बाँकी उपज विवरण';

  @override
  String get outstandingPaymentReport => 'बाँकी भुक्तानी विवरण';

  @override
  String get settlementReceipt => 'हिसाब फर्छ्यौट रसिद';

  @override
  String get allTimeReport => 'सम्पूर्ण उपज विवरण';

  @override
  String get yearlyIncomeSummary => 'वार्षिक आम्दानी सारांश';

  @override
  String get noMerchantsFound => 'कुनै व्यापारी फेला परेन';

  @override
  String get noDeliveriesFound => 'कुनै डेलिभरी फेला परेन';

  @override
  String get noSettlementsFound => 'कुनै हिसाब मिलान फेला परेन';

  @override
  String get settleSelected => 'छनोट सामान मिलान गर्नुहोस्';

  @override
  String get selectItemsToSettle => 'मिलान गर्न सामानहरू छान्नुहोस्';

  @override
  String get customUnit => 'अन्य एकाइ';

  @override
  String get notes => 'कैफियत';

  @override
  String get searchWorkTypes => 'कामको प्रकार खोज्नुहोस्...';

  @override
  String get noWorkTypesFound => 'खोजी अनुसार कुनै कामको प्रकार भेटिएन।';

  @override
  String get noWorkTypesYet => 'अहिलेसम्म कुनै कामको प्रकार थपिएको छैन।';
}
