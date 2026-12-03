import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/task_model.dart';
import 'notification_service.dart';
import 'task_checklist_storage.dart';
import 'task_storage.dart';

class ArchivedTaskEntry {
  final String archiveId;
  final TaskModel task;
  final DateTime archivedAt;
  final List<TaskChecklistItem> checklist;

  ArchivedTaskEntry({
    required this.archiveId,
    required this.task,
    required this.archivedAt,
    required this.checklist,
  });

  Map<String, dynamic> toJson() {
    return {
      'archiveId': archiveId,
      'task': task.toJson(),
      'archivedAt': archivedAt.toIso8601String(),
      'checklist': checklist.map((item) => item.toJson()).toList(),
    };
  }

  factory ArchivedTaskEntry.fromJson(Map<String, dynamic> json) {
    final dynamic rawTask = json['task'];

    if (rawTask is! Map) {
      throw const FormatException('Invalid archived task');
    }

    final List<TaskChecklistItem> checklist = [];

    final dynamic rawChecklist = json['checklist'];

    if (rawChecklist is List) {
      for (final dynamic item in rawChecklist) {
        if (item is Map) {
          checklist.add(
            TaskChecklistItem.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    return ArchivedTaskEntry(
      archiveId:
          json['archiveId']?.toString() ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      task: TaskModel.fromJson(Map<String, dynamic>.from(rawTask)),
      archivedAt:
          DateTime.tryParse(json['archivedAt']?.toString() ?? '') ??
          DateTime.now(),
      checklist: checklist,
    );
  }
}

class TaskArchiveStorage {
  static const String _storageKey = 'archivedTasksV1';

  static Future<List<ArchivedTaskEntry>> getArchivedTasks() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final List<String> rawEntries = prefs.getStringList(_storageKey) ?? [];

    final List<ArchivedTaskEntry> entries = [];

    for (final String raw in rawEntries) {
      try {
        final dynamic decoded = jsonDecode(raw);

        if (decoded is Map) {
          entries.add(
            ArchivedTaskEntry.fromJson(Map<String, dynamic>.from(decoded)),
          );
        }
      } catch (_) {}
    }

    entries.sort(
      (first, second) => second.archivedAt.compareTo(first.archivedAt),
    );

    return entries;
  }

  static Future<void> _save(List<ArchivedTaskEntry> entries) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.setStringList(
      _storageKey,
      entries.map((entry) => jsonEncode(entry.toJson())).toList(),
    );
  }

  static Future<void> replaceAllArchivedTasks(
    List<ArchivedTaskEntry> entries,
  ) async {
    await _save(List<ArchivedTaskEntry>.from(entries));
  }

  static Future<ArchivedTaskEntry?> archiveTask(TaskModel task) async {
    if (!task.completed) {
      return null;
    }

    final bool exists = taskList.any(
      (item) => item.notificationId == task.notificationId,
    );

    if (!exists) {
      return null;
    }

    final List<TaskChecklistItem> checklist =
        await TaskChecklistStorage.getChecklist(task.notificationId);

    final List<ArchivedTaskEntry> archive = await getArchivedTasks();

    archive.removeWhere(
      (entry) => entry.task.notificationId == task.notificationId,
    );

    final ArchivedTaskEntry entry = ArchivedTaskEntry(
      archiveId: DateTime.now().microsecondsSinceEpoch.toString(),
      task: TaskModel.fromJson(Map<String, dynamic>.from(task.toJson())),
      archivedAt: DateTime.now(),
      checklist: checklist
          .map(
            (item) => TaskChecklistItem.fromJson(
              Map<String, dynamic>.from(item.toJson()),
            ),
          )
          .toList(),
    );

    archive.add(entry);

    await _save(archive);

    await NotificationService.cancelNotification(task.notificationId);

    taskList.removeWhere((item) => item.notificationId == task.notificationId);

    await TaskStorage.saveTasks();

    await TaskChecklistStorage.deleteChecklist(task.notificationId);

    return entry;
  }

  static Future<bool> restoreTask(ArchivedTaskEntry entry) async {
    final bool idExists = taskList.any(
      (task) => task.notificationId == entry.task.notificationId,
    );

    if (idExists) {
      return false;
    }

    final TaskModel restored = TaskModel.fromJson(
      Map<String, dynamic>.from(entry.task.toJson()),
    );

    taskList.add(restored);

    await TaskStorage.saveTasks();

    if (entry.checklist.isNotEmpty) {
      await TaskChecklistStorage.saveChecklist(
        restored.notificationId,
        entry.checklist
            .map(
              (item) => TaskChecklistItem.fromJson(
                Map<String, dynamic>.from(item.toJson()),
              ),
            )
            .toList(),
      );
    }

    final List<ArchivedTaskEntry> archive = await getArchivedTasks();

    archive.removeWhere((item) => item.archiveId == entry.archiveId);

    await _save(archive);

    return true;
  }

  static Future<void> deleteArchivedTask(String archiveId) async {
    final List<ArchivedTaskEntry> archive = await getArchivedTasks();

    archive.removeWhere((entry) => entry.archiveId == archiveId);

    await _save(archive);
  }

  static Future<void> clearArchive() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.remove(_storageKey);
  }

  static Future<int> getArchiveCount() async {
    return (await getArchivedTasks()).length;
  }
}
