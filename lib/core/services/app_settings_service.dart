import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

enum CalendarSystem {
  bs, // Bikram Sambat (वि.सं.)
  ad, // Gregorian (ई.सं.)
}

class AppSettings {
  final bool hasCompletedOnboarding;
  final String languageCode;
  final CalendarSystem calendarSystem;
  final bool remindersEnabled;

  const AppSettings({
    this.hasCompletedOnboarding = false,
    this.languageCode = 'ne',
    this.calendarSystem = CalendarSystem.bs,
    this.remindersEnabled = true,
  });

  AppSettings copyWith({
    bool? hasCompletedOnboarding,
    String? languageCode,
    CalendarSystem? calendarSystem,
    bool? remindersEnabled,
  }) {
    return AppSettings(
      hasCompletedOnboarding:
          hasCompletedOnboarding ?? this.hasCompletedOnboarding,
      languageCode: languageCode ?? this.languageCode,
      calendarSystem: calendarSystem ?? this.calendarSystem,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
    'hasCompletedOnboarding': hasCompletedOnboarding,
    'languageCode': languageCode,
    'calendarSystem': calendarSystem.name,
    'remindersEnabled': remindersEnabled,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final calStr = json['calendarSystem'] as String?;
    final cal = calStr == 'ad' ? CalendarSystem.ad : CalendarSystem.bs;
    return AppSettings(
      hasCompletedOnboarding: json['hasCompletedOnboarding'] as bool? ?? false,
      languageCode: json['languageCode'] as String? ?? 'ne',
      calendarSystem: cal,
      remindersEnabled: json['remindersEnabled'] as bool? ?? true,
    );
  }
}

/// Service to persist app-level settings (onboarding completion, language, calendar system).
class AppSettingsService {
  final Future<Directory> Function()? _docsDirProvider;
  AppSettings _cachedSettings;

  AppSettingsService({
    Future<Directory> Function()? docsDirProvider,
    AppSettings? initialSettings,
  })  : _docsDirProvider = docsDirProvider,
        _cachedSettings = initialSettings ?? const AppSettings();

  AppSettings get currentSettings => _cachedSettings;

  Future<AppSettings> loadSettings() async {
    if (kIsWeb) return _cachedSettings;

    if (Platform.environment.containsKey('FLUTTER_TEST') &&
        _docsDirProvider == null) {
      return _cachedSettings;
    }

    try {
      final dir = _docsDirProvider != null
          ? await _docsDirProvider()
          : await getApplicationDocumentsDirectory();
      final file = File(p.join(dir.path, 'app_settings.json'));

      if (await file.exists()) {
        final content = await file.readAsString();
        if (content.trim().isNotEmpty) {
          final json = jsonDecode(content) as Map<String, dynamic>;
          _cachedSettings = AppSettings.fromJson(json);
          return _cachedSettings;
        }
      }
    } catch (_) {
      // Fallback to default in memory if file read fails
    }
    return _cachedSettings;
  }

  Future<void> saveSettings(AppSettings settings) async {
    _cachedSettings = settings;
    if (kIsWeb) return;

    if (Platform.environment.containsKey('FLUTTER_TEST') &&
        _docsDirProvider == null) {
      return;
    }

    try {
      final dir = _docsDirProvider != null
          ? await _docsDirProvider()
          : await getApplicationDocumentsDirectory();
      final file = File(p.join(dir.path, 'app_settings.json'));
      await file.writeAsString(jsonEncode(settings.toJson()));
    } catch (_) {
      // Best-effort file write
    }
  }
}
