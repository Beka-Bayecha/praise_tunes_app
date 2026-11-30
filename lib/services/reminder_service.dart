import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

class ReminderService {
  ReminderService._();

  static const _enabledKey = 'praisetunes_daily_reminders_enabled';
  static const _timeKey = 'praisetunes_daily_reminder_time';
  static const _notificationId = 7412;
  static const _channelId = 'daily_inspiration';

  static final _notifications = FlutterLocalNotificationsPlugin();
  static Future<void>? _initialization;

  static Future<void> configure({
    required bool enabled,
    required TimeOfDay time,
    bool requestPermission = true,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    if (!await preferences.setBool(_enabledKey, enabled)) {
      throw StateError('Could not save the reminder setting.');
    }
    final formattedTime =
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    if (!await preferences.setString(_timeKey, formattedTime)) {
      throw StateError('Could not save the reminder time.');
    }

    if (!enabled) {
      await _ensureInitialized();
      await _notifications.cancel(id: _notificationId);
      return;
    }

    await _ensureInitialized();
    final android = _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final notificationsEnabled = await android?.areNotificationsEnabled();
    if (notificationsEnabled != true && requestPermission) {
      final granted = await android?.requestNotificationsPermission();
      if (granted != true) {
        await preferences.setBool(_enabledKey, false);
        throw StateError('Notification permission was not granted.');
      }
    } else if (notificationsEnabled != true) {
      return;
    }

    final now = timezone.TZDateTime.now(timezone.local);
    var scheduled = timezone.TZDateTime(
      timezone.local,
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    await _notifications.zonedSchedule(
      id: _notificationId,
      title: 'PraiseTunes',
      body: 'Take a moment to enjoy music that inspires you.',
      scheduledDate: scheduled,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Daily inspiration',
          channelDescription: 'Your daily PraiseTunes listening reminder',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  static Future<void> restore() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!(preferences.getBool(_enabledKey) ?? false)) return;
      final time = preferences.getString(_timeKey) ?? '08:00';
      final parts = time.split(':');
      if (parts.length != 2) return;
      final hour = int.tryParse(parts[0]);
      final minute = int.tryParse(parts[1]);
      if (hour == null || minute == null || hour > 23 || minute > 59) return;
      await configure(
        enabled: true,
        time: TimeOfDay(hour: hour, minute: minute),
        requestPermission: false,
      );
    } catch (error, stackTrace) {
      debugPrint('Could not restore the daily reminder: $error\n$stackTrace');
    }
  }

  static Future<void> _ensureInitialized() async {
    final existing = _initialization;
    if (existing != null) return existing;
    final initialization = _initialize();
    _initialization = initialization;
    try {
      await initialization;
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }

  static Future<void> _initialize() async {
    timezone_data.initializeTimeZones();
    final localTimezone = await FlutterTimezone.getLocalTimezone();
    timezone.setLocalLocation(timezone.getLocation(localTimezone.identifier));
    await _notifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
  }
}
