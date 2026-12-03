import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class FocusGoalSettings {
  final int weeklySessionsGoal;
  final int monthlyMinutesGoal;

  const FocusGoalSettings({
    this.weeklySessionsGoal = 28,
    this.monthlyMinutesGoal = 3000,
  });

  FocusGoalSettings copyWith({
    int? weeklySessionsGoal,
    int? monthlyMinutesGoal,
  }) {
    return FocusGoalSettings(
      weeklySessionsGoal: weeklySessionsGoal ?? this.weeklySessionsGoal,
      monthlyMinutesGoal: monthlyMinutesGoal ?? this.monthlyMinutesGoal,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'weeklySessionsGoal': weeklySessionsGoal,
      'monthlyMinutesGoal': monthlyMinutesGoal,
    };
  }

  factory FocusGoalSettings.fromJson(Map<String, dynamic> json) {
    int weekly = _readInt(json['weeklySessionsGoal'], 28);

    int monthly = _readInt(json['monthlyMinutesGoal'], 3000);

    weekly = weekly.clamp(1, 200).toInt();

    monthly = monthly.clamp(30, 50000).toInt();

    return FocusGoalSettings(
      weeklySessionsGoal: weekly,
      monthlyMinutesGoal: monthly,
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

class FocusGoalStorage {
  static const String _key = 'focusGoalSettingsV1';

  static const FocusGoalSettings defaults = FocusGoalSettings();

  // ============================================================
  // LOAD
  // ============================================================

  static Future<FocusGoalSettings> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final String? raw = prefs.getString(_key);

    if (raw == null || raw.trim().isEmpty) {
      return defaults;
    }

    try {
      final dynamic decoded = jsonDecode(raw);

      if (decoded is! Map) {
        return defaults;
      }

      return FocusGoalSettings.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return defaults;
    }
  }

  // ============================================================
  // SAVE
  // ============================================================

  static Future<void> save(FocusGoalSettings settings) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final int safeWeekly = settings.weeklySessionsGoal.clamp(1, 200).toInt();

    final int safeMonthly = settings.monthlyMinutesGoal
        .clamp(30, 50000)
        .toInt();

    final FocusGoalSettings safe = FocusGoalSettings(
      weeklySessionsGoal: safeWeekly,
      monthlyMinutesGoal: safeMonthly,
    );

    await prefs.setString(_key, jsonEncode(safe.toJson()));
  }

  // ============================================================
  // SET WEEKLY
  // ============================================================

  static Future<void> setWeeklySessionsGoal(int value) async {
    final FocusGoalSettings current = await load();

    final int safeValue = value.clamp(1, 200).toInt();

    await save(current.copyWith(weeklySessionsGoal: safeValue));
  }

  // ============================================================
  // SET MONTHLY
  // ============================================================

  static Future<void> setMonthlyMinutesGoal(int value) async {
    final FocusGoalSettings current = await load();

    final int safeValue = value.clamp(30, 50000).toInt();

    await save(current.copyWith(monthlyMinutesGoal: safeValue));
  }

  // ============================================================
  // RESET
  // ============================================================

  static Future<void> reset() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.remove(_key);
  }
}
