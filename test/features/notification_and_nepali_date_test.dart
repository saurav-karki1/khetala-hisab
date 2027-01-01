import 'package:digital_khetala_hisab_kitab/core/services/app_settings_service.dart';
import 'package:digital_khetala_hisab_kitab/core/services/notification_service.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/nepali_date_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nepali_utils/nepali_utils.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(() {
    tz.initializeTimeZones();
  });

  group('Nepali BS Date Utilities & Range Logic', () {
    test('toNepaliNumeral accurately converts integer digits to Devanagari numerals', () {
      expect(toNepaliNumeral(0), '०');
      expect(toNepaliNumeral(5), '५');
      expect(toNepaliNumeral(9), '९');
      expect(toNepaliNumeral(10), '१०');
      expect(toNepaliNumeral(2081), '२०८१');
      expect(toNepaliNumeral(2082), '२०८२');
    });

    test('BS to AD conversion and date range normalization preserves full coverage', () {
      final bsStart = NepaliDateTime(2081, 5, 1);
      final bsEnd = NepaliDateTime(2081, 5, 30);

      final adStart = bsStart.toDateTime();
      final adEnd = bsEnd.toDateTime();

      // Normalize like the picker does
      final normalizedStart = DateTime(
        adStart.year,
        adStart.month,
        adStart.day,
        0,
        0,
        0,
      );
      final normalizedEnd = DateTime(
        adEnd.year,
        adEnd.month,
        adEnd.day,
        23,
        59,
        59,
        999,
      );

      final range = DateTimeRange(start: normalizedStart, end: normalizedEnd);

      expect(range.start.hour, 0);
      expect(range.start.minute, 0);
      expect(range.start.second, 0);
      expect(range.end.hour, 23);
      expect(range.end.minute, 59);
      expect(range.end.second, 59);
      expect(range.end.millisecond, 999);

      // Verify range duration covers the full month (at least 29 days)
      expect(range.end.isAfter(range.start), isTrue);
      expect(range.duration.inDays, greaterThanOrEqualTo(29));

      // Verify an entry on start day is within range
      final entryOnStart = DateTime(adStart.year, adStart.month, adStart.day, 12, 0);
      expect(entryOnStart.isAfter(range.start) && entryOnStart.isBefore(range.end), isTrue);

      // Verify an entry on end day is within range
      final entryOnEnd = DateTime(adEnd.year, adEnd.month, adEnd.day, 20, 0);
      expect(entryOnEnd.isAfter(range.start) && entryOnEnd.isBefore(range.end), isTrue);
    });
  });

  group('NotificationService - Scheduling Invariants & Calculations', () {
    late NotificationService service;
    late tz.Location kathmandu;

    setUp(() {
      service = NotificationService();
      kathmandu = tz.getLocation('Asia/Kathmandu');
      tz.setLocalLocation(kathmandu);
    });

    test('Notification constants and channel setup are correct', () {
      expect(NotificationService.notification5pmId, 1001);
      expect(NotificationService.notification8pmId, 1002);
      expect(NotificationService.channelId, 'hisab_kitab_daily_reminders');
      expect(NotificationService.channelName, contains('दैनिक सम्झना'));
    });

    test('nextInstanceOfTime schedules for today when before target time', () {
      // 10:00 AM Kathmandu time
      final morning = tz.TZDateTime(kathmandu, 2026, 11, 10, 10, 0);

      // 5:00 PM target
      final scheduled5pm = service.nextInstanceOfTime(17, 0, morning);
      expect(scheduled5pm.year, 2026);
      expect(scheduled5pm.month, 11);
      expect(scheduled5pm.day, 10);
      expect(scheduled5pm.hour, 17);
      expect(scheduled5pm.minute, 0);

      // 8:00 PM target
      final scheduled8pm = service.nextInstanceOfTime(20, 0, morning);
      expect(scheduled8pm.year, 2026);
      expect(scheduled8pm.month, 11);
      expect(scheduled8pm.day, 10);
      expect(scheduled8pm.hour, 20);
      expect(scheduled8pm.minute, 0);
    });

    test('nextInstanceOfTime rolls over to tomorrow when target time has passed', () {
      // 5:30 PM Kathmandu time (passed 5:00 PM, but before 8:00 PM)
      final evening = tz.TZDateTime(kathmandu, 2026, 11, 10, 17, 30);

      final next5pm = service.nextInstanceOfTime(17, 0, evening);
      expect(next5pm.year, 2026);
      expect(next5pm.month, 11);
      expect(next5pm.day, 11); // Tomorrow!
      expect(next5pm.hour, 17);
      expect(next5pm.minute, 0);

      final next8pm = service.nextInstanceOfTime(20, 0, evening);
      expect(next8pm.year, 2026);
      expect(next8pm.month, 11);
      expect(next8pm.day, 10); // Today!
      expect(next8pm.hour, 20);
      expect(next8pm.minute, 0);
    });

    test('nextInstanceOfTime rolls both targets to tomorrow when after 8:00 PM', () {
      // 9:00 PM Kathmandu time (passed both 5:00 PM and 8:00 PM)
      final night = tz.TZDateTime(kathmandu, 2026, 11, 10, 21, 0);

      final next5pm = service.nextInstanceOfTime(17, 0, night);
      expect(next5pm.day, 11); // Tomorrow
      expect(next5pm.hour, 17);

      final next8pm = service.nextInstanceOfTime(20, 0, night);
      expect(next8pm.day, 11); // Tomorrow
      expect(next8pm.hour, 20);
    });
  });

  group('AppSettings Reminders Configuration & Persistence', () {
    test('Default settings has remindersEnabled set to true', () {
      const settings = AppSettings();
      expect(settings.remindersEnabled, isTrue);
    });

    test('copyWith updates remindersEnabled flag accurately', () {
      const original = AppSettings(remindersEnabled: true);
      final disabled = original.copyWith(remindersEnabled: false);
      expect(disabled.remindersEnabled, isFalse);
      expect(disabled.languageCode, original.languageCode);
      expect(disabled.calendarSystem, original.calendarSystem);

      final reEnabled = disabled.copyWith(remindersEnabled: true);
      expect(reEnabled.remindersEnabled, isTrue);
    });

    test('toJson and fromJson serialize and deserialize remindersEnabled accurately', () {
      const settingsDisabled = AppSettings(
        languageCode: 'en',
        calendarSystem: CalendarSystem.ad,
        remindersEnabled: false,
      );

      final json = settingsDisabled.toJson();
      expect(json['remindersEnabled'], isFalse);

      final restored = AppSettings.fromJson(json);
      expect(restored.remindersEnabled, isFalse);
      expect(restored.languageCode, 'en');
      expect(restored.calendarSystem, CalendarSystem.ad);

      // Backwards compatibility: if key is omitted in older json, it defaults to true
      final legacyJson = {'languageCode': 'ne', 'calendarSystem': 'bs'};
      final legacyRestored = AppSettings.fromJson(legacyJson);
      expect(legacyRestored.remindersEnabled, isTrue);
    });
  });
}
