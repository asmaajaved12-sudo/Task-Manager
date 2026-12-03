import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class TaskChecklistItem {
  final String id;
  final String text;
  final bool completed;

  const TaskChecklistItem({
    required this.id,
    required this.text,
    this.completed = false,
  });

  TaskChecklistItem copyWith({String? id, String? text, bool? completed}) {
    return TaskChecklistItem(
      id: id ?? this.id,
      text: text ?? this.text,
      completed: completed ?? this.completed,
    );
  }

  Map<String, dynamic> toJson() {
    return {'id': id, 'text': text, 'completed': completed};
  }

  factory TaskChecklistItem.fromJson(Map<String, dynamic> json) {
    return TaskChecklistItem(
      id: json['id']?.toString().trim().isNotEmpty == true
          ? json['id'].toString()
          : DateTime.now().microsecondsSinceEpoch.toString(),

      text: json['text']?.toString() ?? '',

      completed: json['completed'] == true,
    );
  }
}

class TaskChecklistStorage {
  static const String _key = 'taskChecklistsV1';

  // ============================================================
  // READ RAW
  // ============================================================

  static Future<Map<int, List<TaskChecklistItem>>> _readRaw() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final String? raw = prefs.getString(_key);

    if (raw == null || raw.trim().isEmpty) {
      return {};
    }

    try {
      final dynamic decoded = jsonDecode(raw);

      if (decoded is! Map) {
        return {};
      }

      final Map<int, List<TaskChecklistItem>> result = {};

      for (final MapEntry<dynamic, dynamic> entry in decoded.entries) {
        final int? taskId = int.tryParse(entry.key.toString());

        if (taskId == null) {
          continue;
        }

        if (entry.value is! List) {
          continue;
        }

        final List<TaskChecklistItem> items = [];

        final Set<String> seenIds = {};

        for (final dynamic rawItem in entry.value as List) {
          if (rawItem is! Map) {
            continue;
          }

          TaskChecklistItem item = TaskChecklistItem.fromJson(
            Map<String, dynamic>.from(rawItem),
          );

          String id = item.id.trim();

          if (id.isEmpty || seenIds.contains(id)) {
            id = '${DateTime.now().microsecondsSinceEpoch}_${items.length}';

            item = item.copyWith(id: id);
          }

          seenIds.add(id);

          items.add(item);
        }

        if (items.isNotEmpty) {
          result[taskId] = items;
        }
      }

      return result;
    } catch (_) {
      return {};
    }
  }

  // ============================================================
  // WRITE RAW
  // ============================================================

  static Future<void> _writeRaw(Map<int, List<TaskChecklistItem>> data) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final Map<String, dynamic> encoded = {};

    for (final MapEntry<int, List<TaskChecklistItem>> entry in data.entries) {
      if (entry.value.isEmpty) {
        continue;
      }

      encoded[entry.key.toString()] = entry.value
          .map((item) => item.toJson())
          .toList();
    }

    if (encoded.isEmpty) {
      await prefs.remove(_key);

      return;
    }

    await prefs.setString(_key, jsonEncode(encoded));
  }

  // ============================================================
  // GET CHECKLIST
  // ============================================================

  static Future<List<TaskChecklistItem>> getChecklist(int taskId) async {
    final Map<int, List<TaskChecklistItem>> all = await _readRaw();

    return List<TaskChecklistItem>.from(all[taskId] ?? const []);
  }

  // ============================================================
  // SAVE CHECKLIST
  // ============================================================

  static Future<void> saveChecklist(
    int taskId,
    List<TaskChecklistItem> items,
  ) async {
    final Map<int, List<TaskChecklistItem>> all = await _readRaw();

    if (items.isEmpty) {
      all.remove(taskId);
    } else {
      all[taskId] = List<TaskChecklistItem>.from(items);
    }

    await _writeRaw(all);
  }

  // ============================================================
  // DELETE CHECKLIST
  // ============================================================

  static Future<void> deleteChecklist(int taskId) async {
    final Map<int, List<TaskChecklistItem>> all = await _readRaw();

    all.remove(taskId);

    await _writeRaw(all);
  }

  // ============================================================
  // GET ALL
  // ============================================================

  static Future<Map<int, List<TaskChecklistItem>>> getAllChecklists() async {
    final Map<int, List<TaskChecklistItem>> all = await _readRaw();

    final Map<int, List<TaskChecklistItem>> copy = {};

    for (final MapEntry<int, List<TaskChecklistItem>> entry in all.entries) {
      copy[entry.key] = List<TaskChecklistItem>.from(entry.value);
    }

    return copy;
  }

  // ============================================================
  // REPLACE ALL
  // ============================================================

  static Future<void> replaceAll(Map<int, List<TaskChecklistItem>> data) async {
    final Map<int, List<TaskChecklistItem>> safeCopy = {};

    for (final MapEntry<int, List<TaskChecklistItem>> entry in data.entries) {
      if (entry.value.isEmpty) {
        continue;
      }

      safeCopy[entry.key] = List<TaskChecklistItem>.from(entry.value);
    }

    await _writeRaw(safeCopy);
  }

  // ============================================================
  // CLEAR ALL
  // ============================================================

  static Future<void> clearAll() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.remove(_key);
  }

  // ============================================================
  // MANUAL CLEANUP ONLY
  // ============================================================
  //
  // IMPORTANT:
  // This method is intentionally NOT called automatically from
  // TaskChecklistsScreen.
  //
  // Call it only when the caller is 100% certain that the full
  // active task list has already been loaded.
  //
  // ============================================================

  static Future<int> cleanup(Set<int> validTaskIds) async {
    final Map<int, List<TaskChecklistItem>> all = await _readRaw();

    final int before = all.length;

    all.removeWhere((taskId, items) {
      return !validTaskIds.contains(taskId);
    });

    final int removed = before - all.length;

    if (removed > 0) {
      await _writeRaw(all);
    }

    return removed;
  }
}
