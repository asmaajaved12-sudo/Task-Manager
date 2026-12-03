import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/task_model.dart';
import 'category_storage.dart';
import 'focus_goal_storage.dart';
import 'focus_session_storage.dart';
import 'focus_timer_settings.dart';
import 'notification_service.dart';
import 'task_archive_storage.dart';
import 'task_checklist_storage.dart';
import 'task_note_storage.dart';
import 'task_storage.dart';
import 'task_template_storage.dart';

class FullBackupPreview {
  final bool legacy;
  final int version;

  final int tasks;
  final int templates;
  final int checklistTasks;
  final int archivedTasks;
  final int focusSessions;
  final int taskNotes;

  final bool hasFocusTimerState;
  final bool hasFocusSettings;
  final bool hasFocusGoals;
  final bool hasTaskNotes;

  const FullBackupPreview({
    required this.legacy,
    required this.version,
    required this.tasks,
    required this.templates,
    required this.checklistTasks,
    required this.archivedTasks,
    required this.focusSessions,
    required this.taskNotes,
    required this.hasFocusTimerState,
    required this.hasFocusSettings,
    required this.hasFocusGoals,
    required this.hasTaskNotes,
  });
}

class FullBackupRestoreResult {
  final bool legacy;
  final int version;

  final int tasks;
  final int templates;
  final int checklistTasks;
  final int archivedTasks;
  final int focusSessions;
  final int taskNotes;

  const FullBackupRestoreResult({
    required this.legacy,
    required this.version,
    required this.tasks,
    required this.templates,
    required this.checklistTasks,
    required this.archivedTasks,
    required this.focusSessions,
    required this.taskNotes,
  });
}

class FullBackupService {
  static const String backupType = 'TaskManagerFullBackup';

  static const int backupVersion = 6;

  static const String legacyBackupType = 'TaskManagerTaskBackup';

  // ============================================================
  // TASK PREFERENCE KEYS
  // ============================================================

  static const String _customCategoriesKey = 'customTaskCategories';

  static const String _dateFilterKey = 'tasksDateFilter';

  static const String _statusFilterKey = 'tasksStatusFilter';

  static const String _priorityFilterKey = 'tasksPriorityFilter';

  static const String _categoryFilterKey = 'tasksCategoryFilter';

  static const String _repeatFilterKey = 'tasksRepeatFilter';

  static const String _sortKey = 'tasksSortPreference';

  static const String _pinnedOnlyKey = 'tasksPinnedOnly';

  static const String _savedViewsKey = 'tasksSavedViews';

  static const String _groupedViewKey = 'tasksGroupedView';

  static const String _collapsedGroupsKey = 'tasksCollapsedGroups';

  // ============================================================
  // FOCUS TIMER KEYS
  // ============================================================

  static const String _focusPhaseKey = 'focusTimerPhase';

  static const String _focusRemainingKey = 'focusTimerRemainingSeconds';

  static const String _focusRunningKey = 'focusTimerRunning';

  static const String _focusTargetEndKey = 'focusTimerTargetEnd';

  static const String _focusCycleKey = 'focusTimerCycleCount';

  static const String _focusSelectedTaskKey = 'focusTimerSelectedTaskId';

  static const String _focusTodayDateKey = 'focusTimerTodayDate';

  static const String _focusTodaySessionsKey = 'focusTimerTodaySessions';

  static const String _focusSessionTotalKey = 'focusTimerSessionTotalSeconds';

  // ============================================================
  // CREATE BACKUP
  // ============================================================

  static Future<String> createBackupJson() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final List<String> customCategories =
        await CategoryStorage.getCustomCategories();

    final List<TaskTemplate> templates =
        await TaskTemplateStorage.getTemplates();

    final Map<int, List<TaskChecklistItem>> checklists =
        await TaskChecklistStorage.getAllChecklists();

    final List<ArchivedTaskEntry> archive =
        await TaskArchiveStorage.getArchivedTasks();

    final List<FocusSession> focusSessions =
        await FocusSessionStorage.getSessions();

    final FocusTimerSettings focusSettings =
        await FocusTimerSettingsStorage.load();

    final FocusGoalSettings focusGoals = await FocusGoalStorage.load();

    final Map<int, String> taskNotes = await TaskNoteStorage.getAllNotes();

    final bool notificationsEnabled =
        await NotificationService.areNotificationsEnabled();

    final bool soundEnabled = await NotificationService.isSoundEnabled();

    final int reminderBeforeMinutes =
        await NotificationService.getReminderBeforeMinutes();

    // ==========================================================
    // SAVED SMART VIEWS
    // ==========================================================

    final List<dynamic> savedViews = [];

    for (final String raw in prefs.getStringList(_savedViewsKey) ?? []) {
      try {
        savedViews.add(jsonDecode(raw));
      } catch (_) {}
    }

    // ==========================================================
    // CHECKLIST JSON
    // ==========================================================

    final Map<String, dynamic> checklistJson = {};

    for (final MapEntry<int, List<TaskChecklistItem>> entry
        in checklists.entries) {
      checklistJson[entry.key.toString()] = entry.value
          .map((item) => item.toJson())
          .toList();
    }

    // ==========================================================
    // TASK NOTES JSON
    // ==========================================================

    final Map<String, String> noteJson = {};

    for (final MapEntry<int, String> entry in taskNotes.entries) {
      if (entry.value.trim().isEmpty) {
        continue;
      }

      noteJson[entry.key.toString()] = entry.value;
    }

    // ==========================================================
    // FOCUS TIMER
    // ==========================================================

    String phase = prefs.getString(_focusPhaseKey) ?? 'Focus';

    if (!const ['Focus', 'Short Break', 'Long Break'].contains(phase)) {
      phase = 'Focus';
    }

    final int defaultSessionTotal = _phaseSeconds(phase, focusSettings);

    int sessionTotalSeconds =
        prefs.getInt(_focusSessionTotalKey) ?? defaultSessionTotal;

    if (sessionTotalSeconds <= 0) {
      sessionTotalSeconds = defaultSessionTotal;
    }

    int remainingSeconds =
        prefs.getInt(_focusRemainingKey) ?? sessionTotalSeconds;

    final bool wasRunning = prefs.getBool(_focusRunningKey) ?? false;

    final String? targetEndText = prefs.getString(_focusTargetEndKey);

    if (wasRunning && targetEndText != null) {
      final DateTime? targetEnd = DateTime.tryParse(targetEndText);

      if (targetEnd != null) {
        final int liveRemaining = targetEnd
            .difference(DateTime.now())
            .inSeconds;

        remainingSeconds = liveRemaining > 0 ? liveRemaining : 0;
      }
    }

    if (remainingSeconds < 0) {
      remainingSeconds = 0;
    }

    if (remainingSeconds > sessionTotalSeconds) {
      sessionTotalSeconds = remainingSeconds;
    }

    // ==========================================================
    // PAYLOAD
    // ==========================================================

    final Map<String, dynamic> payload = {
      'backupType': backupType,

      'version': backupVersion,

      'exportedAt': DateTime.now().toIso8601String(),

      'tasks': taskList.map((task) => task.toJson()).toList(),

      'customCategories': customCategories,

      'templates': templates.map((template) => template.toJson()).toList(),

      'checklists': checklistJson,

      'archive': archive.map((entry) => entry.toJson()).toList(),

      'focusSessions': focusSessions
          .map((session) => session.toJson())
          .toList(),

      'focusSettings': focusSettings.toJson(),

      'focusGoals': focusGoals.toJson(),

      // NEW IN V6
      'taskNotes': noteJson,

      'focusTimer': {
        'phase': phase,

        'remainingSeconds': remainingSeconds,

        'sessionTotalSeconds': sessionTotalSeconds,

        'cycleCount': prefs.getInt(_focusCycleKey) ?? 0,

        'selectedTaskId': prefs.getInt(_focusSelectedTaskKey),

        'wasRunning': wasRunning,
      },

      'taskPreferences': {
        'dateFilter': prefs.getString(_dateFilterKey) ?? 'All',

        'statusFilter': prefs.getString(_statusFilterKey) ?? 'All',

        'priorityFilter': prefs.getString(_priorityFilterKey) ?? 'All',

        'categoryFilter': prefs.getString(_categoryFilterKey) ?? 'All',

        'repeatFilter': prefs.getString(_repeatFilterKey) ?? 'All',

        'sort': prefs.getString(_sortKey) ?? 'Earliest Due',

        'pinnedOnly': prefs.getBool(_pinnedOnlyKey) ?? false,

        'groupedView': prefs.getBool(_groupedViewKey) ?? false,

        'collapsedGroups': prefs.getStringList(_collapsedGroupsKey) ?? [],

        'savedViews': savedViews,
      },

      'reminders': {
        'notificationsEnabled': notificationsEnabled,

        'soundEnabled': soundEnabled,

        'reminderBeforeMinutes': reminderBeforeMinutes,
      },
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  // ============================================================
  // PREVIEW
  // ============================================================

  static FullBackupPreview preview(String raw) {
    final Map<String, dynamic> root = _decodeRoot(raw);

    final String type = root['backupType']?.toString() ?? '';

    if (type == legacyBackupType) {
      return FullBackupPreview(
        legacy: true,
        version: root['version'] is int ? root['version'] as int : 1,
        tasks: root['tasks'] is List ? (root['tasks'] as List).length : 0,
        templates: 0,
        checklistTasks: 0,
        archivedTasks: 0,
        focusSessions: 0,
        taskNotes: 0,
        hasFocusTimerState: false,
        hasFocusSettings: false,
        hasFocusGoals: false,
        hasTaskNotes: false,
      );
    }

    if (type != backupType) {
      throw const FormatException('Unknown backup type');
    }

    final int version = root['version'] is int ? root['version'] as int : 2;

    if (version > backupVersion) {
      throw const FormatException('Backup was created by a newer app version');
    }

    return FullBackupPreview(
      legacy: false,
      version: version,

      tasks: root['tasks'] is List ? (root['tasks'] as List).length : 0,

      templates: root['templates'] is List
          ? (root['templates'] as List).length
          : 0,

      checklistTasks: root['checklists'] is Map
          ? (root['checklists'] as Map).length
          : 0,

      archivedTasks: root['archive'] is List
          ? (root['archive'] as List).length
          : 0,

      focusSessions: root['focusSessions'] is List
          ? (root['focusSessions'] as List).length
          : 0,

      taskNotes: root['taskNotes'] is Map
          ? (root['taskNotes'] as Map).length
          : 0,

      hasFocusTimerState: root['focusTimer'] is Map,

      hasFocusSettings: root['focusSettings'] is Map,

      hasFocusGoals: root['focusGoals'] is Map,

      hasTaskNotes: root['taskNotes'] is Map,
    );
  }

  // ============================================================
  // RESTORE ENTRY
  // ============================================================

  static Future<FullBackupRestoreResult> restoreFromJson(String raw) async {
    final Map<String, dynamic> root = _decodeRoot(raw);

    final String type = root['backupType']?.toString() ?? '';

    if (type == legacyBackupType) {
      return _restoreLegacyV1(root);
    }

    if (type != backupType) {
      throw const FormatException('Not a Task Manager backup');
    }

    final int version = root['version'] is int ? root['version'] as int : 2;

    if (version > backupVersion) {
      throw const FormatException('This backup requires a newer app version');
    }

    if (version >= 6) {
      return _restoreV6(root);
    }

    if (version == 5) {
      return _restoreV5(root);
    }

    if (version == 4) {
      return _restoreV4(root);
    }

    if (version == 3) {
      return _restoreV3(root);
    }

    return _restoreV2(root);
  }

  // ============================================================
  // RESTORE V6
  // ============================================================

  static Future<FullBackupRestoreResult> _restoreV6(
    Map<String, dynamic> root,
  ) async {
    final _ParsedCoreBackup core = _parseCoreBackup(root);

    final List<FocusSession> focusSessions = _parseFocusSessions(
      root['focusSessions'],
    );

    final FocusTimerSettings focusSettings = _parseFocusSettings(
      root['focusSettings'],
    );

    final FocusGoalSettings focusGoals = _parseFocusGoals(root['focusGoals']);

    final Map<int, String> taskNotes = _parseTaskNotes(root['taskNotes']);

    final Map<String, dynamic> focusTimer = root['focusTimer'] is Map
        ? Map<String, dynamic>.from(root['focusTimer'] as Map)
        : {};

    await _applyCoreBackup(core);

    await FocusSessionStorage.replaceAll(focusSessions);

    await FocusTimerSettingsStorage.save(focusSettings);

    await FocusGoalStorage.save(focusGoals);

    await TaskNoteStorage.replaceAll(taskNotes);

    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await _restoreFocusTimer(
      prefs: prefs,
      data: focusTimer,
      restoredTasks: core.tasks,
      focusSessions: focusSessions,
      timerSettings: focusSettings,
      useStoredSessionTotal: true,
    );

    await NotificationService.restoreFuturePendingReminders();

    return FullBackupRestoreResult(
      legacy: false,
      version: 6,
      tasks: core.tasks.length,
      templates: core.templates.length,
      checklistTasks: core.checklists.length,
      archivedTasks: core.archive.length,
      focusSessions: focusSessions.length,
      taskNotes: taskNotes.length,
    );
  }

  // ============================================================
  // RESTORE V5
  // ============================================================

  static Future<FullBackupRestoreResult> _restoreV5(
    Map<String, dynamic> root,
  ) async {
    final _ParsedCoreBackup core = _parseCoreBackup(root);

    final List<FocusSession> focusSessions = _parseFocusSessions(
      root['focusSessions'],
    );

    final FocusTimerSettings focusSettings = _parseFocusSettings(
      root['focusSettings'],
    );

    final FocusGoalSettings focusGoals = _parseFocusGoals(root['focusGoals']);

    final Map<String, dynamic> focusTimer = root['focusTimer'] is Map
        ? Map<String, dynamic>.from(root['focusTimer'] as Map)
        : {};

    await _applyCoreBackup(core);

    await FocusSessionStorage.replaceAll(focusSessions);

    await FocusTimerSettingsStorage.save(focusSettings);

    await FocusGoalStorage.save(focusGoals);

    // V5 had no Task Notes.
    // Existing notes are intentionally preserved.

    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await _restoreFocusTimer(
      prefs: prefs,
      data: focusTimer,
      restoredTasks: core.tasks,
      focusSessions: focusSessions,
      timerSettings: focusSettings,
      useStoredSessionTotal: true,
    );

    await NotificationService.restoreFuturePendingReminders();

    final Map<int, String> existingNotes = await TaskNoteStorage.getAllNotes();

    return FullBackupRestoreResult(
      legacy: false,
      version: 5,
      tasks: core.tasks.length,
      templates: core.templates.length,
      checklistTasks: core.checklists.length,
      archivedTasks: core.archive.length,
      focusSessions: focusSessions.length,
      taskNotes: existingNotes.length,
    );
  }

  // ============================================================
  // RESTORE V4
  // ============================================================

  static Future<FullBackupRestoreResult> _restoreV4(
    Map<String, dynamic> root,
  ) async {
    final _ParsedCoreBackup core = _parseCoreBackup(root);

    final List<FocusSession> focusSessions = _parseFocusSessions(
      root['focusSessions'],
    );

    final FocusTimerSettings focusSettings = _parseFocusSettings(
      root['focusSettings'],
    );

    final Map<String, dynamic> focusTimer = root['focusTimer'] is Map
        ? Map<String, dynamic>.from(root['focusTimer'] as Map)
        : {};

    await _applyCoreBackup(core);

    await FocusSessionStorage.replaceAll(focusSessions);

    await FocusTimerSettingsStorage.save(focusSettings);

    // V4 had no Focus Goals.
    // Existing Focus Goals are preserved.
    //
    // V4 had no Task Notes.
    // Existing Task Notes are preserved.

    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await _restoreFocusTimer(
      prefs: prefs,
      data: focusTimer,
      restoredTasks: core.tasks,
      focusSessions: focusSessions,
      timerSettings: focusSettings,
      useStoredSessionTotal: true,
    );

    await NotificationService.restoreFuturePendingReminders();

    final Map<int, String> existingNotes = await TaskNoteStorage.getAllNotes();

    return FullBackupRestoreResult(
      legacy: false,
      version: 4,
      tasks: core.tasks.length,
      templates: core.templates.length,
      checklistTasks: core.checklists.length,
      archivedTasks: core.archive.length,
      focusSessions: focusSessions.length,
      taskNotes: existingNotes.length,
    );
  }

  // ============================================================
  // RESTORE V3
  // ============================================================

  static Future<FullBackupRestoreResult> _restoreV3(
    Map<String, dynamic> root,
  ) async {
    final _ParsedCoreBackup core = _parseCoreBackup(root);

    final List<FocusSession> focusSessions = _parseFocusSessions(
      root['focusSessions'],
    );

    final Map<String, dynamic> focusTimer = root['focusTimer'] is Map
        ? Map<String, dynamic>.from(root['focusTimer'] as Map)
        : {};

    await _applyCoreBackup(core);

    await FocusSessionStorage.replaceAll(focusSessions);

    // V3 had no custom Focus Settings,
    // Focus Goals or Task Notes.
    // Existing data is preserved.

    const FocusTimerSettings legacyTimerSettings = FocusTimerSettings();

    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await _restoreFocusTimer(
      prefs: prefs,
      data: focusTimer,
      restoredTasks: core.tasks,
      focusSessions: focusSessions,
      timerSettings: legacyTimerSettings,
      useStoredSessionTotal: false,
    );

    await NotificationService.restoreFuturePendingReminders();

    final Map<int, String> existingNotes = await TaskNoteStorage.getAllNotes();

    return FullBackupRestoreResult(
      legacy: false,
      version: 3,
      tasks: core.tasks.length,
      templates: core.templates.length,
      checklistTasks: core.checklists.length,
      archivedTasks: core.archive.length,
      focusSessions: focusSessions.length,
      taskNotes: existingNotes.length,
    );
  }

  // ============================================================
  // RESTORE V2
  // ============================================================

  static Future<FullBackupRestoreResult> _restoreV2(
    Map<String, dynamic> root,
  ) async {
    final _ParsedCoreBackup core = _parseCoreBackup(root);

    await _applyCoreBackup(core);

    // V2 had no Focus data or Task Notes.
    // Existing newer data is preserved.

    await NotificationService.restoreFuturePendingReminders();

    final List<FocusSession> existingFocus =
        await FocusSessionStorage.getSessions();

    final Map<int, String> existingNotes = await TaskNoteStorage.getAllNotes();

    return FullBackupRestoreResult(
      legacy: false,
      version: 2,
      tasks: core.tasks.length,
      templates: core.templates.length,
      checklistTasks: core.checklists.length,
      archivedTasks: core.archive.length,
      focusSessions: existingFocus.length,
      taskNotes: existingNotes.length,
    );
  }

  // ============================================================
  // RESTORE LEGACY V1
  // ============================================================

  static Future<FullBackupRestoreResult> _restoreLegacyV1(
    Map<String, dynamic> root,
  ) async {
    final List<TaskModel> importedTasks = _parseTasks(root['tasks']);

    final List<String> customCategories = _parseStrings(
      root['customCategories'],
    );

    final Map<String, dynamic> preferences = root['taskPreferences'] is Map
        ? Map<String, dynamic>.from(root['taskPreferences'] as Map)
        : {};

    final Map<String, dynamic> reminders = root['reminders'] is Map
        ? Map<String, dynamic>.from(root['reminders'] as Map)
        : {};

    await NotificationService.cancelAll();

    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.setStringList(_customCategoriesKey, customCategories);

    await _restorePreferences(prefs, preferences);

    await _restoreReminderSettings(reminders);

    taskList
      ..clear()
      ..addAll(importedTasks);

    await TaskStorage.saveTasks();

    await TaskChecklistStorage.clearAll();

    // Legacy V1 did not contain Notes.
    // Existing Task Notes stay untouched.

    await NotificationService.restoreFuturePendingReminders();

    final Map<int, String> existingNotes = await TaskNoteStorage.getAllNotes();

    return FullBackupRestoreResult(
      legacy: true,
      version: 1,
      tasks: importedTasks.length,
      templates: (await TaskTemplateStorage.getTemplates()).length,
      checklistTasks: 0,
      archivedTasks: (await TaskArchiveStorage.getArchivedTasks()).length,
      focusSessions: (await FocusSessionStorage.getSessions()).length,
      taskNotes: existingNotes.length,
    );
  }

  // ============================================================
  // CORE PARSER
  // ============================================================

  static _ParsedCoreBackup _parseCoreBackup(Map<String, dynamic> root) {
    final List<TaskModel> importedTasks = _parseTasks(root['tasks']);

    final List<String> categories = _parseStrings(root['customCategories']);

    final List<TaskTemplate> templates = _parseTemplates(root['templates']);

    final Map<int, List<TaskChecklistItem>> allChecklists = _parseChecklists(
      root['checklists'],
    );

    final Set<int> activeIds = importedTasks
        .map((task) => task.notificationId)
        .toSet();

    final Map<int, List<TaskChecklistItem>> validChecklists = {};

    for (final MapEntry<int, List<TaskChecklistItem>> entry
        in allChecklists.entries) {
      if (activeIds.contains(entry.key)) {
        validChecklists[entry.key] = entry.value;
      }
    }

    final List<ArchivedTaskEntry> archive = _parseArchive(root['archive']);

    final Map<String, dynamic> preferences = root['taskPreferences'] is Map
        ? Map<String, dynamic>.from(root['taskPreferences'] as Map)
        : {};

    final Map<String, dynamic> reminders = root['reminders'] is Map
        ? Map<String, dynamic>.from(root['reminders'] as Map)
        : {};

    return _ParsedCoreBackup(
      tasks: importedTasks,
      customCategories: categories,
      templates: templates,
      checklists: validChecklists,
      archive: archive,
      preferences: preferences,
      reminders: reminders,
    );
  }

  // ============================================================
  // APPLY CORE
  // ============================================================

  static Future<void> _applyCoreBackup(_ParsedCoreBackup core) async {
    await NotificationService.cancelAll();

    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.setStringList(_customCategoriesKey, core.customCategories);

    await _restorePreferences(prefs, core.preferences);

    await _restoreReminderSettings(core.reminders);

    taskList
      ..clear()
      ..addAll(core.tasks);

    await TaskStorage.saveTasks();

    await TaskTemplateStorage.replaceAll(core.templates);

    await TaskChecklistStorage.replaceAll(core.checklists);

    await TaskArchiveStorage.replaceAllArchivedTasks(core.archive);
  }

  // ============================================================
  // RESTORE FOCUS TIMER
  // ============================================================

  static Future<void> _restoreFocusTimer({
    required SharedPreferences prefs,
    required Map<String, dynamic> data,
    required List<TaskModel> restoredTasks,
    required List<FocusSession> focusSessions,
    required FocusTimerSettings timerSettings,
    required bool useStoredSessionTotal,
  }) async {
    String phase = data['phase']?.toString() ?? 'Focus';

    if (!const ['Focus', 'Short Break', 'Long Break'].contains(phase)) {
      phase = 'Focus';
    }

    final int defaultTotal = _phaseSeconds(phase, timerSettings);

    int remaining = data['remainingSeconds'] is int
        ? data['remainingSeconds'] as int
        : int.tryParse(data['remainingSeconds']?.toString() ?? '') ??
              defaultTotal;

    if (remaining < 0) {
      remaining = 0;
    }

    int sessionTotal;

    if (useStoredSessionTotal) {
      sessionTotal = data['sessionTotalSeconds'] is int
          ? data['sessionTotalSeconds'] as int
          : int.tryParse(data['sessionTotalSeconds']?.toString() ?? '') ??
                defaultTotal;
    } else {
      sessionTotal = defaultTotal;
    }

    if (sessionTotal <= 0) {
      sessionTotal = defaultTotal;
    }

    if (remaining > sessionTotal) {
      sessionTotal = remaining;
    }

    int cycles = data['cycleCount'] is int
        ? data['cycleCount'] as int
        : int.tryParse(data['cycleCount']?.toString() ?? '') ?? 0;

    if (cycles < 0) {
      cycles = 0;
    }

    int? selectedTaskId;

    if (data['selectedTaskId'] is int) {
      selectedTaskId = data['selectedTaskId'] as int;
    } else {
      selectedTaskId = int.tryParse(data['selectedTaskId']?.toString() ?? '');
    }

    if (selectedTaskId != null) {
      final bool taskExists = restoredTasks.any(
        (task) => task.notificationId == selectedTaskId && !task.completed,
      );

      if (!taskExists) {
        selectedTaskId = null;
      }
    }

    await prefs.setString(_focusPhaseKey, phase);

    await prefs.setInt(_focusRemainingKey, remaining);

    await prefs.setInt(_focusSessionTotalKey, sessionTotal);

    await prefs.setBool(_focusRunningKey, false);

    await prefs.remove(_focusTargetEndKey);

    await prefs.setInt(_focusCycleKey, cycles);

    if (selectedTaskId != null) {
      await prefs.setInt(_focusSelectedTaskKey, selectedTaskId);
    } else {
      await prefs.remove(_focusSelectedTaskKey);
    }

    final DateTime now = DateTime.now();

    final String today =
        '${now.year}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';

    final int todayCount = focusSessions.where((session) {
      final DateTime date = session.completedAt;

      return date.year == now.year &&
          date.month == now.month &&
          date.day == now.day;
    }).length;

    await prefs.setString(_focusTodayDateKey, today);

    await prefs.setInt(_focusTodaySessionsKey, todayCount);
  }

  // ============================================================
  // PHASE DURATION
  // ============================================================

  static int _phaseSeconds(String phase, FocusTimerSettings settings) {
    switch (phase) {
      case 'Short Break':
        return settings.shortBreakMinutes * 60;

      case 'Long Break':
        return settings.longBreakMinutes * 60;

      default:
        return settings.focusMinutes * 60;
    }
  }

  // ============================================================
  // DECODE ROOT
  // ============================================================

  static Map<String, dynamic> _decodeRoot(String raw) {
    final String trimmed = raw.trim();

    if (trimmed.isEmpty) {
      throw const FormatException('Backup is empty');
    }

    final dynamic decoded = jsonDecode(trimmed);

    if (decoded is! Map) {
      throw const FormatException('Invalid backup');
    }

    return Map<String, dynamic>.from(decoded);
  }

  // ============================================================
  // TASKS
  // ============================================================

  static List<TaskModel> _parseTasks(dynamic raw) {
    if (raw is! List) {
      throw const FormatException('Backup has no task list');
    }

    final List<TaskModel> tasks = [];

    final Set<int> ids = {};

    for (final dynamic value in raw) {
      if (value is! Map) {
        throw const FormatException('Invalid task');
      }

      final TaskModel task = TaskModel.fromJson(
        Map<String, dynamic>.from(value),
      );

      if (!ids.add(task.notificationId)) {
        throw const FormatException('Duplicate task IDs in backup');
      }

      tasks.add(task);
    }

    return tasks;
  }

  // ============================================================
  // TEMPLATES
  // ============================================================

  static List<TaskTemplate> _parseTemplates(dynamic raw) {
    if (raw == null) {
      return [];
    }

    if (raw is! List) {
      throw const FormatException('Invalid templates');
    }

    final List<TaskTemplate> templates = [];

    for (final dynamic value in raw) {
      if (value is Map) {
        templates.add(TaskTemplate.fromJson(Map<String, dynamic>.from(value)));
      }
    }

    return templates;
  }

  // ============================================================
  // CHECKLISTS
  // ============================================================

  static Map<int, List<TaskChecklistItem>> _parseChecklists(dynamic raw) {
    if (raw == null) {
      return {};
    }

    if (raw is! Map) {
      throw const FormatException('Invalid checklists');
    }

    final Map<int, List<TaskChecklistItem>> result = {};

    for (final MapEntry<dynamic, dynamic> entry in raw.entries) {
      final int? taskId = int.tryParse(entry.key.toString());

      if (taskId == null || entry.value is! List) {
        continue;
      }

      final List<TaskChecklistItem> items = [];

      for (final dynamic value in entry.value as List) {
        if (value is Map) {
          final TaskChecklistItem item = TaskChecklistItem.fromJson(
            Map<String, dynamic>.from(value),
          );

          if (item.text.trim().isNotEmpty) {
            items.add(item);
          }
        }
      }

      if (items.isNotEmpty) {
        result[taskId] = items;
      }
    }

    return result;
  }

  // ============================================================
  // ARCHIVE
  // ============================================================

  static List<ArchivedTaskEntry> _parseArchive(dynamic raw) {
    if (raw == null) {
      return [];
    }

    if (raw is! List) {
      throw const FormatException('Invalid archive');
    }

    final List<ArchivedTaskEntry> entries = [];

    for (final dynamic value in raw) {
      if (value is Map) {
        entries.add(
          ArchivedTaskEntry.fromJson(Map<String, dynamic>.from(value)),
        );
      }
    }

    return entries;
  }

  // ============================================================
  // FOCUS SESSIONS
  // ============================================================

  static List<FocusSession> _parseFocusSessions(dynamic raw) {
    if (raw == null) {
      return [];
    }

    if (raw is! List) {
      throw const FormatException('Invalid focus session history');
    }

    final List<FocusSession> sessions = [];

    final Set<String> ids = {};

    for (final dynamic value in raw) {
      if (value is! Map) {
        continue;
      }

      final FocusSession session = FocusSession.fromJson(
        Map<String, dynamic>.from(value),
      );

      if (ids.add(session.id)) {
        sessions.add(session);
      }
    }

    sessions.sort((first, second) {
      return second.completedAt.compareTo(first.completedAt);
    });

    return sessions;
  }

  // ============================================================
  // FOCUS SETTINGS
  // ============================================================

  static FocusTimerSettings _parseFocusSettings(dynamic raw) {
    if (raw is Map) {
      return FocusTimerSettings.fromJson(Map<String, dynamic>.from(raw));
    }

    return FocusTimerSettingsStorage.defaults;
  }

  // ============================================================
  // FOCUS GOALS
  // ============================================================

  static FocusGoalSettings _parseFocusGoals(dynamic raw) {
    if (raw is Map) {
      return FocusGoalSettings.fromJson(Map<String, dynamic>.from(raw));
    }

    return FocusGoalStorage.defaults;
  }

  // ============================================================
  // TASK NOTES
  // ============================================================

  static Map<int, String> _parseTaskNotes(dynamic raw) {
    if (raw == null) {
      return {};
    }

    if (raw is! Map) {
      throw const FormatException('Invalid task notes');
    }

    final Map<int, String> notes = {};

    for (final MapEntry<dynamic, dynamic> entry in raw.entries) {
      final int? taskId = int.tryParse(entry.key.toString());

      if (taskId == null) {
        continue;
      }

      final String note = entry.value?.toString() ?? '';

      if (note.trim().isEmpty) {
        continue;
      }

      notes[taskId] = note;
    }

    return notes;
  }

  // ============================================================
  // STRING LIST
  // ============================================================

  static List<String> _parseStrings(dynamic raw) {
    if (raw is! List) {
      return [];
    }

    final List<String> result = [];

    for (final dynamic value in raw) {
      if (value == null) {
        continue;
      }

      final String text = value.toString().trim();

      if (text.isEmpty) {
        continue;
      }

      final bool exists = result.any(
        (existing) => existing.toLowerCase() == text.toLowerCase(),
      );

      if (!exists) {
        result.add(text);
      }
    }

    return result;
  }

  // ============================================================
  // PREFERENCES
  // ============================================================

  static Future<void> _restorePreferences(
    SharedPreferences prefs,
    Map<String, dynamic> data,
  ) async {
    await prefs.setString(
      _dateFilterKey,
      data['dateFilter']?.toString() ?? 'All',
    );

    await prefs.setString(
      _statusFilterKey,
      data['statusFilter']?.toString() ?? 'All',
    );

    await prefs.setString(
      _priorityFilterKey,
      data['priorityFilter']?.toString() ?? 'All',
    );

    await prefs.setString(
      _categoryFilterKey,
      data['categoryFilter']?.toString() ?? 'All',
    );

    await prefs.setString(
      _repeatFilterKey,
      data['repeatFilter']?.toString() ?? 'All',
    );

    await prefs.setString(_sortKey, data['sort']?.toString() ?? 'Earliest Due');

    await prefs.setBool(_pinnedOnlyKey, data['pinnedOnly'] == true);

    await prefs.setBool(_groupedViewKey, data['groupedView'] == true);

    await prefs.setStringList(
      _collapsedGroupsKey,
      _parseStrings(data['collapsedGroups']),
    );

    final List<String> savedViews = [];

    if (data['savedViews'] is List) {
      for (final dynamic value in data['savedViews'] as List) {
        if (value is Map) {
          savedViews.add(jsonEncode(Map<String, dynamic>.from(value)));
        } else if (value is String) {
          try {
            jsonDecode(value);

            savedViews.add(value);
          } catch (_) {}
        }
      }
    }

    await prefs.setStringList(_savedViewsKey, savedViews);
  }

  // ============================================================
  // REMINDERS
  // ============================================================

  static Future<void> _restoreReminderSettings(
    Map<String, dynamic> reminders,
  ) async {
    final dynamic notifications = reminders['notificationsEnabled'];

    final dynamic sound = reminders['soundEnabled'];

    final dynamic minutes = reminders['reminderBeforeMinutes'];

    if (notifications is bool) {
      await NotificationService.setNotificationsEnabled(notifications);
    }

    if (sound is bool) {
      await NotificationService.setSoundEnabled(sound);
    }

    if (minutes is int && const [5, 10, 15, 30].contains(minutes)) {
      await NotificationService.setReminderBeforeMinutes(minutes);
    }
  }
}

// ============================================================
// INTERNAL CORE MODEL
// ============================================================

class _ParsedCoreBackup {
  final List<TaskModel> tasks;

  final List<String> customCategories;

  final List<TaskTemplate> templates;

  final Map<int, List<TaskChecklistItem>> checklists;

  final List<ArchivedTaskEntry> archive;

  final Map<String, dynamic> preferences;

  final Map<String, dynamic> reminders;

  const _ParsedCoreBackup({
    required this.tasks,
    required this.customCategories,
    required this.templates,
    required this.checklists,
    required this.archive,
    required this.preferences,
    required this.reminders,
  });
}
