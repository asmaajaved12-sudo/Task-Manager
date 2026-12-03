import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../models/task_model.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  // ============================================================
  // PREFERENCE KEYS
  // ============================================================

  static const String _notificationsEnabledKey = 'notificationsEnabled';

  static const String _soundEnabledKey = 'notificationSoundEnabled';

  static const String _reminderBeforeKey = 'reminderBeforeMinutes';

  // ============================================================
  // AVAILABLE REMINDER TIMES
  // ============================================================

  static const List<int> reminderOptions = [5, 10, 15, 30];

  static const int _defaultReminderBeforeMinutes = 10;

  static const int _preReminderOffset = 1000000000;

  // ============================================================
  // INITIALIZE
  // ============================================================

  static Future<void> initialize() async {
    tz.initializeTimeZones();

    try {
      final currentTimeZone = await FlutterTimezone.getLocalTimezone();

      tz.setLocalLocation(tz.getLocation(currentTimeZone.identifier));
    } catch (e) {
      // Use default timezone if detection fails.
    }

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings(
          requestAlertPermission: true,
          requestBadgePermission: true,
          requestSoundPermission: true,
        );

    const InitializationSettings settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _notifications.initialize(settings: settings);

    final bool enabled = await areNotificationsEnabled();

    if (enabled) {
      await requestPermission();

      await restoreFuturePendingReminders();
    }
  }

  // ============================================================
  // REQUEST PERMISSION
  // ============================================================

  static Future<void> requestPermission() async {
    final AndroidFlutterLocalNotificationsPlugin? androidPlugin = _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    await androidPlugin?.requestNotificationsPermission();
  }

  // ============================================================
  // NOTIFICATIONS ENABLED?
  // ============================================================

  static Future<bool> areNotificationsEnabled() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    return prefs.getBool(_notificationsEnabledKey) ?? true;
  }

  // ============================================================
  // SET NOTIFICATIONS
  // ============================================================

  static Future<void> setNotificationsEnabled(bool enabled) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.setBool(_notificationsEnabledKey, enabled);

    if (enabled) {
      await requestPermission();

      await restoreFuturePendingReminders();
    } else {
      await cancelAll();
    }
  }

  // ============================================================
  // SOUND ENABLED?
  // ============================================================

  static Future<bool> isSoundEnabled() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    return prefs.getBool(_soundEnabledKey) ?? true;
  }

  // ============================================================
  // SET SOUND
  // ============================================================

  static Future<void> setSoundEnabled(bool enabled) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.setBool(_soundEnabledKey, enabled);

    final bool notificationsEnabled = await areNotificationsEnabled();

    if (notificationsEnabled) {
      await restoreFuturePendingReminders();
    }
  }

  // ============================================================
  // GET REMINDER BEFORE TIME
  // ============================================================

  static Future<int> getReminderBeforeMinutes() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final int savedValue =
        prefs.getInt(_reminderBeforeKey) ?? _defaultReminderBeforeMinutes;

    if (reminderOptions.contains(savedValue)) {
      return savedValue;
    }

    return _defaultReminderBeforeMinutes;
  }

  // ============================================================
  // SET REMINDER BEFORE TIME
  // ============================================================

  static Future<void> setReminderBeforeMinutes(int minutes) async {
    if (!reminderOptions.contains(minutes)) {
      return;
    }

    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.setInt(_reminderBeforeKey, minutes);

    final bool notificationsEnabled = await areNotificationsEnabled();

    if (notificationsEnabled) {
      // Existing future reminders ko new timing
      // ke according reschedule karega.
      await restoreFuturePendingReminders();
    }
  }

  // ============================================================
  // NOTIFICATION DETAILS
  // ============================================================

  static NotificationDetails _getNotificationDetails({
    required bool soundEnabled,
  }) {
    final AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          soundEnabled ? 'task_reminders_sound' : 'task_reminders_silent',
          soundEnabled ? 'Task Reminders' : 'Silent Task Reminders',
          channelDescription: soundEnabled
              ? 'Task reminders with sound'
              : 'Task reminders without sound',
          importance: Importance.max,
          priority: Priority.high,
          playSound: soundEnabled,
          enableVibration: true,
        );

    final DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: soundEnabled,
    );

    return NotificationDetails(android: androidDetails, iOS: iosDetails);
  }

  // ============================================================
  // PARSE TIME
  // ============================================================

  static TimeOfDay _parseTime(String time) {
    try {
      final String value = time.trim();

      if (value.toUpperCase().contains('AM') ||
          value.toUpperCase().contains('PM')) {
        final List<String> parts = value.split(' ');

        if (parts.length < 2) {
          return TimeOfDay.now();
        }

        final List<String> timeParts = parts[0].split(':');

        if (timeParts.length < 2) {
          return TimeOfDay.now();
        }

        int hour = int.parse(timeParts[0]);

        final int minute = int.parse(timeParts[1]);

        final String period = parts[1].toUpperCase();

        if (period == 'PM' && hour != 12) {
          hour += 12;
        }

        if (period == 'AM' && hour == 12) {
          hour = 0;
        }

        return TimeOfDay(hour: hour, minute: minute);
      }

      final List<String> parts = value.split(':');

      if (parts.length < 2) {
        return TimeOfDay.now();
      }

      return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
    } catch (e) {
      return TimeOfDay.now();
    }
  }

  // ============================================================
  // TASK DUE DATE + TIME
  // ============================================================

  static DateTime _getTaskDueDateTime(TaskModel task) {
    final TimeOfDay taskTime = _parseTime(task.time);

    return DateTime(
      task.date.year,
      task.date.month,
      task.date.day,
      taskTime.hour,
      taskTime.minute,
    );
  }

  // ============================================================
  // PRE-REMINDER ID
  // ============================================================

  static int _getPreReminderId(int mainNotificationId) {
    if (mainNotificationId < _preReminderOffset) {
      return mainNotificationId + _preReminderOffset;
    }

    return mainNotificationId - _preReminderOffset;
  }

  // ============================================================
  // RESTORE REMINDERS
  // ============================================================

  static Future<void> restoreFuturePendingReminders() async {
    final bool notificationsEnabled = await areNotificationsEnabled();

    if (!notificationsEnabled) {
      return;
    }

    final DateTime now = DateTime.now();

    for (final TaskModel task in taskList) {
      final DateTime dueDateTime = _getTaskDueDateTime(task);

      if (task.completed) {
        await cancelNotification(task.notificationId);

        continue;
      }

      if (!dueDateTime.isAfter(now)) {
        await cancelNotification(task.notificationId);

        continue;
      }

      await scheduleTaskReminder(
        id: task.notificationId,
        title: task.title,
        description: task.description,
        scheduledDateTime: dueDateTime,
      );
    }
  }

  // ============================================================
  // TEST NOTIFICATION
  // ============================================================

  static Future<bool> showTestNotification() async {
    final bool enabled = await areNotificationsEnabled();

    if (!enabled) {
      return false;
    }

    final bool soundEnabled = await isSoundEnabled();

    final int reminderMinutes = await getReminderBeforeMinutes();

    final NotificationDetails details = _getNotificationDetails(
      soundEnabled: soundEnabled,
    );

    await _notifications.show(
      id: 999999999,
      title: 'Task Manager',
      body:
          'Notifications are working. Reminder is set to $reminderMinutes minutes before.',
      notificationDetails: details,
    );

    return true;
  }

  // ============================================================
  // SCHEDULE TASK REMINDERS
  // ============================================================

  static Future<void> scheduleTaskReminder({
    required int id,
    required String title,
    required String description,
    required DateTime scheduledDateTime,
  }) async {
    final bool notificationsEnabled = await areNotificationsEnabled();

    if (!notificationsEnabled) {
      await cancelNotification(id);

      return;
    }

    final DateTime now = DateTime.now();

    if (!scheduledDateTime.isAfter(now)) {
      await cancelNotification(id);

      return;
    }

    final bool soundEnabled = await isSoundEnabled();

    final int reminderBeforeMinutes = await getReminderBeforeMinutes();

    final NotificationDetails details = _getNotificationDetails(
      soundEnabled: soundEnabled,
    );

    // Old reminder remove.
    await cancelNotification(id);

    // ==========================================================
    // PRE-REMINDER
    // ==========================================================

    final DateTime preReminderDateTime = scheduledDateTime.subtract(
      Duration(minutes: reminderBeforeMinutes),
    );

    final int preReminderId = _getPreReminderId(id);

    if (preReminderDateTime.isAfter(now)) {
      final tz.TZDateTime preReminderDate = tz.TZDateTime(
        tz.local,
        preReminderDateTime.year,
        preReminderDateTime.month,
        preReminderDateTime.day,
        preReminderDateTime.hour,
        preReminderDateTime.minute,
      );

      await _notifications.zonedSchedule(
        id: preReminderId,
        title: 'Task Due in $reminderBeforeMinutes Minutes',
        body: description.trim().isEmpty ? title : '$title • $description',
        scheduledDate: preReminderDate,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: 'pre:$id',
      );
    }

    // ==========================================================
    // ACTUAL DUE-TIME REMINDER
    // ==========================================================

    final tz.TZDateTime dueDate = tz.TZDateTime(
      tz.local,
      scheduledDateTime.year,
      scheduledDateTime.month,
      scheduledDateTime.day,
      scheduledDateTime.hour,
      scheduledDateTime.minute,
    );

    await _notifications.zonedSchedule(
      id: id,
      title: 'Task Reminder',
      body: description.trim().isEmpty ? title : '$title • $description',
      scheduledDate: dueDate,
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: 'due:$id',
    );
  }

  // ============================================================
  // CANCEL TASK'S BOTH REMINDERS
  // ============================================================

  static Future<void> cancelNotification(int id) async {
    final int preReminderId = _getPreReminderId(id);

    await _notifications.cancel(id: id);

    await _notifications.cancel(id: preReminderId);
  }

  // ============================================================
  // CANCEL EVERYTHING
  // ============================================================

  static Future<void> cancelAll() async {
    await _notifications.cancelAll();
  }
}
