import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class FocusTimerSettings {
  final int focusMinutes;
  final int shortBreakMinutes;
  final int longBreakMinutes;
  final int sessionsBeforeLongBreak;
  final int dailyGoal;
  final bool autoStartBreaks;
  final bool autoStartFocus;

  const FocusTimerSettings({
    this.focusMinutes = 25,
    this.shortBreakMinutes = 5,
    this.longBreakMinutes = 15,
    this.sessionsBeforeLongBreak = 4,
    this.dailyGoal = 4,
    this.autoStartBreaks = false,
    this.autoStartFocus = false,
  });

  FocusTimerSettings copyWith({
    int? focusMinutes,
    int? shortBreakMinutes,
    int? longBreakMinutes,
    int? sessionsBeforeLongBreak,
    int? dailyGoal,
    bool? autoStartBreaks,
    bool? autoStartFocus,
  }) {
    return FocusTimerSettings(
      focusMinutes: focusMinutes ?? this.focusMinutes,
      shortBreakMinutes: shortBreakMinutes ?? this.shortBreakMinutes,
      longBreakMinutes: longBreakMinutes ?? this.longBreakMinutes,
      sessionsBeforeLongBreak:
          sessionsBeforeLongBreak ?? this.sessionsBeforeLongBreak,
      dailyGoal: dailyGoal ?? this.dailyGoal,
      autoStartBreaks: autoStartBreaks ?? this.autoStartBreaks,
      autoStartFocus: autoStartFocus ?? this.autoStartFocus,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'focusMinutes': focusMinutes,
      'shortBreakMinutes': shortBreakMinutes,
      'longBreakMinutes': longBreakMinutes,
      'sessionsBeforeLongBreak': sessionsBeforeLongBreak,
      'dailyGoal': dailyGoal,
      'autoStartBreaks': autoStartBreaks,
      'autoStartFocus': autoStartFocus,
    };
  }

  factory FocusTimerSettings.fromJson(Map<String, dynamic> json) {
    int readInt(String key, int fallback, int min, int max) {
      final int value = json[key] is int
          ? json[key] as int
          : int.tryParse(json[key]?.toString() ?? '') ?? fallback;

      return value.clamp(min, max);
    }

    return FocusTimerSettings(
      focusMinutes: readInt('focusMinutes', 25, 5, 120),
      shortBreakMinutes: readInt('shortBreakMinutes', 5, 1, 60),
      longBreakMinutes: readInt('longBreakMinutes', 15, 5, 120),
      sessionsBeforeLongBreak: readInt('sessionsBeforeLongBreak', 4, 2, 12),
      dailyGoal: readInt('dailyGoal', 4, 1, 20),
      autoStartBreaks: json['autoStartBreaks'] == true,
      autoStartFocus: json['autoStartFocus'] == true,
    );
  }
}

class FocusTimerSettingsStorage {
  static const String _key = 'focusTimerSettingsV1';

  static const FocusTimerSettings defaults = FocusTimerSettings();

  static Future<FocusTimerSettings> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final String? raw = prefs.getString(_key);

    if (raw == null || raw.trim().isEmpty) {
      return defaults;
    }

    try {
      final dynamic decoded = jsonDecode(raw);

      if (decoded is Map) {
        return FocusTimerSettings.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}

    return defaults;
  }

  static Future<void> save(FocusTimerSettings settings) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.setString(_key, jsonEncode(settings.toJson()));
  }

  static Future<void> reset() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.remove(_key);
  }
}
