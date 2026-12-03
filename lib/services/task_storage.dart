import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/task_model.dart';
import 'notification_service.dart';

class TaskStorage {
  static const String _taskKey = 'tasks';

  // ============================================================
  // SAVE
  // ============================================================

  static Future<void> saveTasks() async {
    final _RecurringResult result = _processRecurringTasks();

    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final List<String> encodedTasks = taskList.map((task) {
      return jsonEncode(task.toJson());
    }).toList();

    await prefs.setStringList(_taskKey, encodedTasks);

    // Cancel removed generated reminders
    for (final int id in result.cancelNotificationIds) {
      await NotificationService.cancelNotification(id);
    }

    // Schedule generated recurring tasks
    for (final TaskModel task in result.generatedTasks) {
      final DateTime due = _getTaskDueDateTime(task);

      if (due.isAfter(DateTime.now())) {
        await NotificationService.scheduleTaskReminder(
          id: task.notificationId,
          title: task.title,
          description: task.description,
          scheduledDateTime: due,
        );
      }
    }
  }

  // ============================================================
  // LOAD
  // ============================================================

  static Future<void> loadTasks() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final List<String>? savedTasks = prefs.getStringList(_taskKey);

    if (savedTasks == null) {
      return;
    }

    taskList.clear();

    for (final String item in savedTasks) {
      try {
        final Map<String, dynamic> decoded = Map<String, dynamic>.from(
          jsonDecode(item),
        );

        taskList.add(TaskModel.fromJson(decoded));
      } catch (_) {
        // Ignore corrupt entry.
      }
    }
  }

  // ============================================================
  // CLEAR
  // ============================================================

  static Future<void> clearTasks() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.remove(_taskKey);

    taskList.clear();
  }

  // ============================================================
  // RECURRING PROCESSOR
  // ============================================================

  static _RecurringResult _processRecurringTasks() {
    final List<TaskModel> generatedTasks = [];

    final List<int> cancelNotificationIds = [];

    final List<TaskModel> snapshot = List<TaskModel>.from(taskList);

    // ==========================================================
    // CREATE NEXT OCCURRENCE
    // ==========================================================

    for (final TaskModel task in snapshot) {
      if (!_isRecurring(task)) {
        continue;
      }

      if (task.completed && task.generatedNextNotificationId == null) {
        final DateTime nextDate = _getNextRecurringDate(task.date, task.repeat);

        final TaskModel nextTask = TaskModel(
          title: task.title,
          description: task.description,
          category: task.category,
          date: nextDate,
          time: task.time,
          priority: task.priority,
          completed: false,
          completedAt: null,
          repeat: task.repeat,

          // NEW:
          // recurring series stays pinned
          pinned: task.pinned,
        );

        task.generatedNextNotificationId = nextTask.notificationId;

        taskList.add(nextTask);

        generatedTasks.add(nextTask);
      }
    }

    // ==========================================================
    // REMOVE GENERATED CHILD AFTER UNDO
    // ==========================================================

    final List<TaskModel> secondPass = List<TaskModel>.from(taskList);

    for (final TaskModel task in secondPass) {
      if (!_isRecurring(task)) {
        continue;
      }

      if (task.completed) {
        continue;
      }

      final int? generatedId = task.generatedNextNotificationId;

      if (generatedId == null) {
        continue;
      }

      TaskModel? generatedTask;

      for (final TaskModel possible in taskList) {
        if (possible.notificationId == generatedId) {
          generatedTask = possible;

          break;
        }
      }

      if (generatedTask != null && !generatedTask.completed) {
        taskList.remove(generatedTask);

        generatedTasks.removeWhere(
          (item) => item.notificationId == generatedId,
        );

        cancelNotificationIds.add(generatedId);

        task.generatedNextNotificationId = null;
      } else if (generatedTask == null || generatedTask.completed) {
        task.generatedNextNotificationId = null;
      }
    }

    return _RecurringResult(
      generatedTasks: generatedTasks,
      cancelNotificationIds: cancelNotificationIds,
    );
  }

  // ============================================================
  // RECURRING CHECK
  // ============================================================

  static bool _isRecurring(TaskModel task) {
    return task.repeat == 'Daily' ||
        task.repeat == 'Weekly' ||
        task.repeat == 'Monthly';
  }

  // ============================================================
  // NEXT DATE
  // ============================================================

  static DateTime _getNextRecurringDate(DateTime currentDate, String repeat) {
    if (repeat == 'Daily') {
      return DateTime(currentDate.year, currentDate.month, currentDate.day + 1);
    }

    if (repeat == 'Weekly') {
      return DateTime(currentDate.year, currentDate.month, currentDate.day + 7);
    }

    if (repeat == 'Monthly') {
      return _nextMonthDate(currentDate);
    }

    return currentDate;
  }

  // ============================================================
  // SAFE MONTHLY DATE
  // ============================================================

  static DateTime _nextMonthDate(DateTime currentDate) {
    int nextYear = currentDate.year;

    int nextMonth = currentDate.month + 1;

    if (nextMonth > 12) {
      nextMonth = 1;
      nextYear++;
    }

    final int lastDay = DateTime(nextYear, nextMonth + 1, 0).day;

    final int targetDay = currentDate.day > lastDay ? lastDay : currentDate.day;

    return DateTime(nextYear, nextMonth, targetDay);
  }

  // ============================================================
  // TIME PARSER
  // ============================================================

  static TimeOfDayData _parseTime(String value) {
    try {
      final String time = value.trim();

      if (time.toUpperCase().contains('AM') ||
          time.toUpperCase().contains('PM')) {
        final List<String> parts = time.split(' ');

        if (parts.length < 2) {
          return TimeOfDayData.now();
        }

        final List<String> pieces = parts[0].split(':');

        if (pieces.length < 2) {
          return TimeOfDayData.now();
        }

        int hour = int.parse(pieces[0]);

        final int minute = int.parse(pieces[1]);

        final String period = parts[1].toUpperCase();

        if (period == 'PM' && hour != 12) {
          hour += 12;
        }

        if (period == 'AM' && hour == 12) {
          hour = 0;
        }

        return TimeOfDayData(hour: hour, minute: minute);
      }

      final List<String> pieces = time.split(':');

      if (pieces.length < 2) {
        return TimeOfDayData.now();
      }

      return TimeOfDayData(
        hour: int.parse(pieces[0]),
        minute: int.parse(pieces[1]),
      );
    } catch (_) {
      return TimeOfDayData.now();
    }
  }

  // ============================================================
  // DUE DATE/TIME
  // ============================================================

  static DateTime _getTaskDueDateTime(TaskModel task) {
    final TimeOfDayData time = _parseTime(task.time);

    return DateTime(
      task.date.year,
      task.date.month,
      task.date.day,
      time.hour,
      time.minute,
    );
  }
}

// ============================================================
// RESULT
// ============================================================

class _RecurringResult {
  final List<TaskModel> generatedTasks;

  final List<int> cancelNotificationIds;

  const _RecurringResult({
    required this.generatedTasks,
    required this.cancelNotificationIds,
  });
}

// ============================================================
// INTERNAL TIME CLASS
// ============================================================

class TimeOfDayData {
  final int hour;
  final int minute;

  const TimeOfDayData({required this.hour, required this.minute});

  factory TimeOfDayData.now() {
    final DateTime now = DateTime.now();

    return TimeOfDayData(hour: now.hour, minute: now.minute);
  }
}
