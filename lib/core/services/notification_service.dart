import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// Service for managing local scheduled notifications in Digital Khetala Hisab-Kitab.
///
/// Dispatches twice-daily reminders (5:00 PM and 8:00 PM) to ensure agricultural
/// and daily-wage work entries are recorded without requiring an internet connection.
class NotificationService {
  static const int notification5pmId = 1001;
  static const int notification8pmId = 1002;

  static const String channelId = 'hisab_kitab_daily_reminders';
  static const String channelName = 'दैनिक सम्झना (Daily Reminders)';
  static const String channelDescription =
      'कामदारहरूको दैनिक हिसाब र हाजिरी प्रविष्टिको सम्झना (Daily work entry reminders)';

  final FlutterLocalNotificationsPlugin _notificationsPlugin;
  bool _initialized = false;

  NotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _notificationsPlugin = plugin ?? FlutterLocalNotificationsPlugin();

  /// Initializes timezone data and the Android notification channel.
  Future<void> initialize() async {
    if (_initialized) return;

    tz.initializeTimeZones();
    try {
      final timezoneInfo = await FlutterTimezone.getLocalTimezone();
      final String timeZoneName = timezoneInfo.identifier;
      tz.setLocalLocation(tz.getLocation(timeZoneName));
    } catch (_) {
      try {
        tz.setLocalLocation(tz.getLocation('Asia/Kathmandu'));
      } catch (_) {
        tz.setLocalLocation(tz.local);
      }
    }

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);

    await _notificationsPlugin.initialize(settings: initSettings);

    if (!kIsWeb && Platform.isAndroid) {
      final androidPlugin = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        const channel = AndroidNotificationChannel(
          channelId,
          channelName,
          description: channelDescription,
          importance: Importance.high,
          enableVibration: true,
          playSound: true,
        );
        await androidPlugin.createNotificationChannel(channel);
      }
    }

    _initialized = true;
  }

  /// Requests notification permission on Android 13+ (API 33+).
  Future<bool> requestPermission() async {
    if (kIsWeb || !Platform.isAndroid) return true;

    final androidPlugin = _notificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      final granted = await androidPlugin.requestNotificationsPermission();
      return granted ?? false;
    }
    return true;
  }

  /// Calculates the next occurrence of [hour]:[minute] in local time.
  tz.TZDateTime nextInstanceOfTime(int hour, int minute, [tz.TZDateTime? from]) {
    final now = from ?? tz.TZDateTime.now(tz.local);
    var scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }
    return scheduledDate;
  }

  /// Schedules the two daily work-entry reminders (5:00 PM and 8:00 PM).
  ///
  /// Prevents duplicate schedules by canceling any existing notifications first.
  Future<void> scheduleDailyReminders() async {
    await initialize();

    await cancelAllReminders();

    const androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    );

    const notificationDetails = NotificationDetails(android: androidDetails);

    // 1. First reminder at 5:00 PM (17:00)
    final scheduled5pm = nextInstanceOfTime(17, 0);
    await _notificationsPlugin.zonedSchedule(
      id: notification5pmId,
      title: 'Hisab Kitab',
      body: 'आज काममा आउनुभएका कामदारहरूको विवरण हाल्नुभयो? छुटेको छ भने अहिले नै हाल्नुहोस्।',
      scheduledDate: scheduled5pm,
      notificationDetails: notificationDetails,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );

    // 2. Second reminder at 8:00 PM (20:00)
    final scheduled8pm = nextInstanceOfTime(20, 0);
    await _notificationsPlugin.zonedSchedule(
      id: notification8pmId,
      title: 'Hisab Kitab',
      body: 'आजको कामदारहरूको हिसाब-किताब भर्नुभयो त? हाल्न बिर्सनुभएको त छैन?',
      scheduledDate: scheduled8pm,
      notificationDetails: notificationDetails,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  /// Cancels both scheduled reminders.
  Future<void> cancelAllReminders() async {
    await _notificationsPlugin.cancel(id: notification5pmId);
    await _notificationsPlugin.cancel(id: notification8pmId);
  }

  /// Checks whether reminders are currently scheduled.
  Future<bool> areRemindersScheduled() async {
    final pending = await _notificationsPlugin.pendingNotificationRequests();
    return pending.any(
      (n) => n.id == notification5pmId || n.id == notification8pmId,
    );
  }
}
