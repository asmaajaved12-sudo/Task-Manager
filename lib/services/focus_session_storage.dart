import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class FocusSession {
  final String id;

  final DateTime completedAt;

  final int durationMinutes;

  final int? taskId;

  final String? taskTitle;

  const FocusSession({
    required this.id,
    required this.completedAt,
    required this.durationMinutes,
    this.taskId,
    this.taskTitle,
  });

  // ============================================================
  // COPY
  // ============================================================

  FocusSession copyWith({
    String? id,
    DateTime? completedAt,
    int? durationMinutes,
    int? taskId,
    String? taskTitle,
    bool clearTaskId = false,
    bool clearTaskTitle = false,
  }) {
    return FocusSession(
      id: id ?? this.id,

      completedAt: completedAt ?? this.completedAt,

      durationMinutes: durationMinutes ?? this.durationMinutes,

      taskId: clearTaskId ? null : taskId ?? this.taskId,

      taskTitle: clearTaskTitle ? null : taskTitle ?? this.taskTitle,
    );
  }

  // ============================================================
  // JSON
  // ============================================================

  Map<String, dynamic> toJson() {
    return {
      'id': id,

      'completedAt': completedAt.toIso8601String(),

      'durationMinutes': durationMinutes,

      'taskId': taskId,

      'taskTitle': taskTitle,
    };
  }

  // ============================================================
  // FROM JSON
  // ============================================================

  factory FocusSession.fromJson(Map<String, dynamic> json) {
    String id = json['id']?.toString().trim() ?? '';

    if (id.isEmpty) {
      id = 'focus_${DateTime.now().microsecondsSinceEpoch}';
    }

    DateTime completedAt = DateTime.now();

    final dynamic completedRaw =
        json['completedAt'] ?? json['completed_at'] ?? json['date'];

    if (completedRaw is String) {
      completedAt = DateTime.tryParse(completedRaw) ?? DateTime.now();
    } else if (completedRaw is int) {
      try {
        completedAt = DateTime.fromMillisecondsSinceEpoch(completedRaw);
      } catch (_) {}
    }

    int durationMinutes = _readInt(
      json['durationMinutes'] ?? json['duration'] ?? json['minutes'],
      25,
    );

    if (durationMinutes <= 0) {
      durationMinutes = 25;
    }

    int? taskId;

    final dynamic rawTaskId = json['taskId'] ?? json['task_id'];

    if (rawTaskId is int) {
      taskId = rawTaskId;
    } else if (rawTaskId is num) {
      taskId = rawTaskId.toInt();
    } else {
      taskId = int.tryParse(rawTaskId?.toString() ?? '');
    }

    String? taskTitle =
        json['taskTitle']?.toString() ?? json['task_title']?.toString();

    if (taskTitle != null) {
      taskTitle = taskTitle.trim();

      if (taskTitle.isEmpty) {
        taskTitle = null;
      }
    }

    return FocusSession(
      id: id,
      completedAt: completedAt,
      durationMinutes: durationMinutes,
      taskId: taskId,
      taskTitle: taskTitle,
    );
  }

  static int _readInt(dynamic value, int fallback) {
    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }
}

class FocusSessionStorage {
  static const String _key = 'focusSessionsV1';

  // These are read-only migration fallbacks.
  // They are not deleted automatically.
  static const List<String> _legacyKeys = [
    'focusSessionHistory',
    'focusSessions',
    'focusHistoryV1',
  ];

  // ============================================================
  // READ RAW
  // ============================================================

  static Future<List<FocusSession>> _readRaw() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    String? raw = prefs.getString(_key);

    // ==========================================================
    // LEGACY FALLBACK
    // ==========================================================

    if (raw == null || raw.trim().isEmpty) {
      for (final String key in _legacyKeys) {
        final String? legacy = prefs.getString(key);

        if (legacy != null && legacy.trim().isNotEmpty) {
          raw = legacy;

          break;
        }
      }
    }

    if (raw == null || raw.trim().isEmpty) {
      return [];
    }

    try {
      final dynamic decoded = jsonDecode(raw);

      if (decoded is! List) {
        return [];
      }

      final List<FocusSession> result = [];

      final Set<String> ids = {};

      int generatedCounter = 0;

      for (final dynamic value in decoded) {
        if (value is! Map) {
          continue;
        }

        FocusSession session = FocusSession.fromJson(
          Map<String, dynamic>.from(value),
        );

        String id = session.id.trim();

        if (id.isEmpty || ids.contains(id)) {
          do {
            id =
                'focus_${DateTime.now().microsecondsSinceEpoch}_$generatedCounter';

            generatedCounter++;
          } while (ids.contains(id));

          session = session.copyWith(id: id);
        }

        ids.add(id);

        result.add(session);
      }

      result.sort((first, second) {
        return second.completedAt.compareTo(first.completedAt);
      });

      return result;
    } catch (_) {
      return [];
    }
  }

  // ============================================================
  // WRITE RAW
  // ============================================================

  static Future<void> _writeRaw(List<FocusSession> sessions) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    if (sessions.isEmpty) {
      await prefs.remove(_key);

      return;
    }

    final List<FocusSession> sorted = List<FocusSession>.from(sessions);

    sorted.sort((first, second) {
      return second.completedAt.compareTo(first.completedAt);
    });

    await prefs.setString(
      _key,
      jsonEncode(sorted.map((session) => session.toJson()).toList()),
    );
  }

  // ============================================================
  // GET SESSIONS
  // ============================================================

  static Future<List<FocusSession>> getSessions() async {
    return _readRaw();
  }

  // ============================================================
  // RECORD SESSION
  // ============================================================

  static Future<FocusSession> recordSession({
    required int durationMinutes,
    int? taskId,
    String? taskTitle,
    DateTime? completedAt,
    String? id,
  }) async {
    int safeDuration = durationMinutes;

    if (safeDuration <= 0) {
      safeDuration = 1;
    }

    final String cleanTitle = taskTitle?.trim() ?? '';

    final FocusSession session = FocusSession(
      id: id?.trim().isNotEmpty == true
          ? id!.trim()
          : 'focus_${DateTime.now().microsecondsSinceEpoch}',

      completedAt: completedAt ?? DateTime.now(),

      durationMinutes: safeDuration,

      taskId: taskId,

      taskTitle: cleanTitle.isEmpty ? null : cleanTitle,
    );

    final List<FocusSession> sessions = await _readRaw();

    sessions.removeWhere((existing) {
      return existing.id == session.id;
    });

    sessions.add(session);

    await _writeRaw(sessions);

    return session;
  }

  // ============================================================
  // ADD EXISTING SESSION
  // ============================================================

  static Future<void> addSession(FocusSession session) async {
    final List<FocusSession> sessions = await _readRaw();

    sessions.removeWhere((existing) {
      return existing.id == session.id;
    });

    sessions.add(session);

    await _writeRaw(sessions);
  }

  // ============================================================
  // DELETE SESSION
  // ============================================================

  static Future<void> deleteSession(String sessionId) async {
    final List<FocusSession> sessions = await _readRaw();

    sessions.removeWhere((session) {
      return session.id == sessionId;
    });

    await _writeRaw(sessions);
  }

  // ============================================================
  // CLEAR HISTORY
  // ============================================================

  static Future<void> clearHistory() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.remove(_key);
  }

  // ============================================================
  // TODAY SESSION COUNT
  // ============================================================

  static Future<int> getTodaySessionCount() async {
    final List<FocusSession> sessions = await _readRaw();

    final DateTime now = DateTime.now();

    return sessions.where((session) {
      final DateTime date = session.completedAt;

      return date.year == now.year &&
          date.month == now.month &&
          date.day == now.day;
    }).length;
  }

  // ============================================================
  // TODAY MINUTES
  // ============================================================

  static Future<int> getTodayFocusMinutes() async {
    final List<FocusSession> sessions = await _readRaw();

    final DateTime now = DateTime.now();

    return sessions
        .where((session) {
          final DateTime date = session.completedAt;

          return date.year == now.year &&
              date.month == now.month &&
              date.day == now.day;
        })
        .fold<int>(0, (total, session) {
          return total + session.durationMinutes;
        });
  }

  // ============================================================
  // REPLACE ALL
  // ============================================================

  static Future<void> replaceAll(List<FocusSession> sessions) async {
    final List<FocusSession> safe = [];

    final Set<String> ids = {};

    int counter = 0;

    for (final FocusSession original in sessions) {
      FocusSession session = original;

      String id = session.id.trim();

      if (id.isEmpty || ids.contains(id)) {
        do {
          id =
              'focus_restore_${DateTime.now().microsecondsSinceEpoch}_$counter';

          counter++;
        } while (ids.contains(id));

        session = session.copyWith(id: id);
      }

      ids.add(id);

      safe.add(session);
    }

    await _writeRaw(safe);
  }

  // ============================================================
  // DELETE ALL FOR TASK
  // ============================================================

  static Future<int> deleteForTask(int taskId) async {
    final List<FocusSession> sessions = await _readRaw();

    final int before = sessions.length;

    sessions.removeWhere((session) {
      return session.taskId == taskId;
    });

    final int removed = before - sessions.length;

    if (removed > 0) {
      await _writeRaw(sessions);
    }

    return removed;
  }
}
