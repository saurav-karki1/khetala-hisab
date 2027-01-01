import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:digital_khetala_hisab_kitab/core/services/app_settings_service.dart';

void main() {
  group('AppSettingsService Tests', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('app_settings_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('default settings are onboarding=false, ne, bs', () {
      final service = AppSettingsService();
      expect(service.currentSettings.hasCompletedOnboarding, isFalse);
      expect(service.currentSettings.languageCode, equals('ne'));
      expect(service.currentSettings.calendarSystem, equals(CalendarSystem.bs));
    });

    test('saveSettings persists and loadSettings retrieves values correctly', () async {
      final service = AppSettingsService(docsDirProvider: () async => tempDir);

      final initial = await service.loadSettings();
      expect(initial.hasCompletedOnboarding, isFalse);

      final updated = initial.copyWith(
        hasCompletedOnboarding: true,
        languageCode: 'en',
        calendarSystem: CalendarSystem.ad,
      );
      await service.saveSettings(updated);

      // Verify file exists
      final file = File('${tempDir.path}/app_settings.json');
      expect(await file.exists(), isTrue);

      // Create new service instance with same directory
      final service2 = AppSettingsService(docsDirProvider: () async => tempDir);
      final loaded = await service2.loadSettings();

      expect(loaded.hasCompletedOnboarding, isTrue);
      expect(loaded.languageCode, equals('en'));
      expect(loaded.calendarSystem, equals(CalendarSystem.ad));
    });

    test('corrupted file gracefully falls back to default settings', () async {
      final file = File('${tempDir.path}/app_settings.json');
      await file.writeAsString('{not valid json}');

      final service = AppSettingsService(docsDirProvider: () async => tempDir);
      final loaded = await service.loadSettings();

      expect(loaded.hasCompletedOnboarding, isFalse);
      expect(loaded.languageCode, equals('ne'));
      expect(loaded.calendarSystem, equals(CalendarSystem.bs));
    });
  });
}
