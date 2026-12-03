import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/task_model.dart';
import '../services/category_storage.dart';
import '../services/notification_service.dart';
import '../services/task_storage.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  final TextEditingController searchController = TextEditingController();

  Timer? _refreshTimer;

  String searchText = '';

  String selectedDateFilter = 'All';
  String selectedStatusFilter = 'All';
  String selectedPriorityFilter = 'All';
  String selectedCategoryFilter = 'All';
  String selectedRepeatFilter = 'All';
  String selectedSort = 'Earliest Due';

  bool pinnedOnly = false;
  bool groupedView = false;

  bool preferencesLoaded = false;
  bool routeArgumentsRead = false;

  List<String> availableCategories = List<String>.from(
    CategoryStorage.defaultCategories,
  );

  Map<String, dynamic> routeArguments = {};

  final Set<int> _selectedTaskIds = {};

  final Set<String> _collapsedGroups = {};

  List<_SavedTaskView> savedViews = [];

  static const Duration _dueSoonDuration = Duration(minutes: 60);

  static const List<String> _groupNames = [
    'Overdue',
    'Today',
    'Tomorrow',
    'Upcoming',
    'Completed',
  ];

  // ============================================================
  // PREFERENCE KEYS
  // ============================================================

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

  static const String _customCategoriesKey = 'customTaskCategories';

  // ============================================================
  // OPTIONS
  // ============================================================

  static const List<String> _dateFilters = [
    'All',
    'Today',
    'Tomorrow',
    'Due Soon',
    'Overdue',
  ];

  static const List<String> _statusFilters = [
    'All',
    'Pending',
    'Completed',
    'Completed Today',
  ];

  static const List<String> _priorityFilters = ['All', 'High', 'Medium', 'Low'];

  static const List<String> _repeatFilters = [
    'All',
    'One-time',
    'Daily',
    'Weekly',
    'Monthly',
  ];

  static const List<String> _sortOptions = [
    'Earliest Due',
    'Latest Due',
    'High Priority',
    'A-Z',
  ];

  bool get _selectionMode => _selectedTaskIds.isNotEmpty;

  int get _selectedCount => _selectedTaskIds.length;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    _loadData();
    _startRefreshTimer();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (routeArgumentsRead) {
      return;
    }

    final Object? arguments = ModalRoute.of(context)?.settings.arguments;

    if (arguments is Map) {
      routeArguments = Map<String, dynamic>.from(arguments);
    }

    routeArgumentsRead = true;

    if (preferencesLoaded) {
      setState(() {
        _applyRouteArguments();
      });
    }
  }

  void _startRefreshTimer() {
    _refreshTimer?.cancel();

    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) {
        return;
      }

      setState(() {});
    });
  }

  // ============================================================
  // LOAD
  // ============================================================

  Future<void> _loadData() async {
    await _refreshCategories();

    final SharedPreferences prefs = await SharedPreferences.getInstance();

    String dateFilter = prefs.getString(_dateFilterKey) ?? 'All';

    String statusFilter = prefs.getString(_statusFilterKey) ?? 'All';

    String priorityFilter = prefs.getString(_priorityFilterKey) ?? 'All';

    String categoryFilter = prefs.getString(_categoryFilterKey) ?? 'All';

    String repeatFilter = prefs.getString(_repeatFilterKey) ?? 'All';

    String sort = prefs.getString(_sortKey) ?? 'Earliest Due';

    final bool savedPinnedOnly = prefs.getBool(_pinnedOnlyKey) ?? false;

    final bool savedGroupedView = prefs.getBool(_groupedViewKey) ?? false;

    final List<String> savedCollapsedGroups =
        prefs.getStringList(_collapsedGroupsKey) ?? [];

    final Set<String> validCollapsed = savedCollapsedGroups
        .where((group) => _groupNames.contains(group))
        .toSet();

    final List<_SavedTaskView> loadedViews = [];

    final List<String> savedViewStrings =
        prefs.getStringList(_savedViewsKey) ?? [];

    for (final String raw in savedViewStrings) {
      try {
        final dynamic decoded = jsonDecode(raw);

        if (decoded is Map) {
          loadedViews.add(
            _SavedTaskView.fromJson(Map<String, dynamic>.from(decoded)),
          );
        }
      } catch (_) {}
    }

    if (!_dateFilters.contains(dateFilter)) {
      dateFilter = 'All';
    }

    if (!_statusFilters.contains(statusFilter)) {
      statusFilter = 'All';
    }

    if (!_priorityFilters.contains(priorityFilter)) {
      priorityFilter = 'All';
    }

    if (!_repeatFilters.contains(repeatFilter)) {
      repeatFilter = 'All';
    }

    if (!_sortOptions.contains(sort)) {
      sort = 'Earliest Due';
    }

    if (categoryFilter != 'All') {
      final bool exists = availableCategories.any(
        (category) => category.toLowerCase() == categoryFilter.toLowerCase(),
      );

      if (!exists) {
        categoryFilter = 'All';
      }
    }

    if (!mounted) {
      return;
    }

    setState(() {
      selectedDateFilter = dateFilter;
      selectedStatusFilter = statusFilter;
      selectedPriorityFilter = priorityFilter;
      selectedCategoryFilter = categoryFilter;
      selectedRepeatFilter = repeatFilter;
      selectedSort = sort;

      pinnedOnly = savedPinnedOnly;
      groupedView = savedGroupedView;

      _collapsedGroups
        ..clear()
        ..addAll(validCollapsed);

      savedViews = loadedViews;

      preferencesLoaded = true;

      if (routeArgumentsRead) {
        _applyRouteArguments();
      }
    });
  }

  Future<void> _refreshCategories() async {
    final List<String> categories = await CategoryStorage.getAllCategories();

    for (final TaskModel task in taskList) {
      final String value = task.category.trim();

      if (value.isEmpty) {
        continue;
      }

      final bool exists = categories.any(
        (category) => category.toLowerCase() == value.toLowerCase(),
      );

      if (!exists) {
        categories.add(value);
      }
    }

    if (!mounted) {
      return;
    }

    setState(() {
      availableCategories = categories;
    });
  }

  // ============================================================
  // ROUTE ARGUMENTS
  // ============================================================

  void _applyRouteArguments() {
    if (routeArguments.isEmpty) {
      return;
    }

    if (routeArguments['clearFilters'] == true) {
      selectedDateFilter = 'All';
      selectedStatusFilter = 'All';
      selectedPriorityFilter = 'All';
      selectedCategoryFilter = 'All';
      selectedRepeatFilter = 'All';
      pinnedOnly = false;
    }

    final dynamic date = routeArguments['dateFilter'];

    final dynamic status = routeArguments['statusFilter'];

    final dynamic priority = routeArguments['priorityFilter'];

    final dynamic category = routeArguments['categoryFilter'];

    final dynamic repeat = routeArguments['repeatFilter'];

    final dynamic pinned = routeArguments['pinnedOnly'];

    if (date is String && _dateFilters.contains(date)) {
      selectedDateFilter = date;
    }

    if (status is String && _statusFilters.contains(status)) {
      selectedStatusFilter = status;
    }

    if (priority is String && _priorityFilters.contains(priority)) {
      selectedPriorityFilter = priority;
    }

    if (category is String) {
      final bool exists = availableCategories.any(
        (item) => item.toLowerCase() == category.toLowerCase(),
      );

      if (exists) {
        selectedCategoryFilter = category;
      }
    }

    if (repeat is String && _repeatFilters.contains(repeat)) {
      selectedRepeatFilter = repeat;
    }

    if (pinned is bool) {
      pinnedOnly = pinned;
    }
  }

  // ============================================================
  // SAVE PREFS
  // ============================================================

  Future<void> _savePreferences() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.setString(_dateFilterKey, selectedDateFilter);

    await prefs.setString(_statusFilterKey, selectedStatusFilter);

    await prefs.setString(_priorityFilterKey, selectedPriorityFilter);

    await prefs.setString(_categoryFilterKey, selectedCategoryFilter);

    await prefs.setString(_repeatFilterKey, selectedRepeatFilter);

    await prefs.setString(_sortKey, selectedSort);

    await prefs.setBool(_pinnedOnlyKey, pinnedOnly);

    await prefs.setBool(_groupedViewKey, groupedView);

    await prefs.setStringList(_collapsedGroupsKey, _collapsedGroups.toList());
  }

  // ============================================================
  // BACKUP
  // ============================================================

  Future<Map<String, dynamic>> _buildBackupPayload() async {
    final List<String> customCategories =
        await CategoryStorage.getCustomCategories();

    final bool notificationsEnabled =
        await NotificationService.areNotificationsEnabled();

    final bool soundEnabled = await NotificationService.isSoundEnabled();

    final int reminderMinutes =
        await NotificationService.getReminderBeforeMinutes();

    return {
      'backupType': 'TaskManagerTaskBackup',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),

      'tasks': taskList.map((task) => task.toJson()).toList(),

      'customCategories': customCategories,

      'taskPreferences': {
        'dateFilter': selectedDateFilter,
        'statusFilter': selectedStatusFilter,
        'priorityFilter': selectedPriorityFilter,
        'categoryFilter': selectedCategoryFilter,
        'repeatFilter': selectedRepeatFilter,
        'sort': selectedSort,
        'pinnedOnly': pinnedOnly,
        'groupedView': groupedView,
        'collapsedGroups': _collapsedGroups.toList(),
        'savedViews': savedViews.map((view) => view.toJson()).toList(),
      },

      'reminders': {
        'notificationsEnabled': notificationsEnabled,
        'soundEnabled': soundEnabled,
        'reminderBeforeMinutes': reminderMinutes,
      },
    };
  }

  Future<void> _exportBackupToClipboard() async {
    try {
      final Map<String, dynamic> backup = await _buildBackupPayload();

      final String prettyJson = const JsonEncoder.withIndent(
        '  ',
      ).convert(backup);

      await Clipboard.setData(ClipboardData(text: prettyJson));

      if (!mounted) {
        return;
      }

      Navigator.of(context).pop();

      _showMessage(
        'Backup copied to clipboard. Save this JSON somewhere safe.',
      );
    } catch (_) {
      _showMessage('Backup could not be created.');
    }
  }

  List<String> _readStringList(dynamic raw) {
    if (raw is! List) {
      return [];
    }

    final List<String> values = [];

    for (final dynamic item in raw) {
      if (item == null) {
        continue;
      }

      final String value = item.toString().trim();

      if (value.isEmpty) {
        continue;
      }

      if (!values.any(
        (existing) => existing.toLowerCase() == value.toLowerCase(),
      )) {
        values.add(value);
      }
    }

    return values;
  }

  Future<void> _importBackupFromClipboard() async {
    try {
      final ClipboardData? clipboard = await Clipboard.getData(
        Clipboard.kTextPlain,
      );

      final String raw = clipboard?.text?.trim() ?? '';

      if (raw.isEmpty) {
        _showMessage('Clipboard is empty.');

        return;
      }

      final dynamic decoded = jsonDecode(raw);

      if (decoded is! Map) {
        throw const FormatException();
      }

      final Map<String, dynamic> backup = Map<String, dynamic>.from(decoded);

      if (backup['backupType'] != 'TaskManagerTaskBackup') {
        _showMessage('This is not a valid Task Manager backup.');

        return;
      }

      final dynamic rawTasks = backup['tasks'];

      if (rawTasks is! List) {
        _showMessage('Backup does not contain valid task data.');

        return;
      }

      final List<TaskModel> importedTasks = [];

      for (final dynamic rawTask in rawTasks) {
        if (rawTask is! Map) {
          throw const FormatException();
        }

        importedTasks.add(
          TaskModel.fromJson(Map<String, dynamic>.from(rawTask)),
        );
      }

      if (!mounted) {
        return;
      }

      final bool? confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            icon: const Icon(Icons.restore),
            title: const Text('Restore Backup?'),
            content: Text(
              'Current task data will be replaced with ${importedTasks.length} ${importedTasks.length == 1 ? 'task' : 'tasks'} from this backup.\n\nYour profile and app theme will not be changed.',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext, false);
                },
                child: const Text('Cancel'),
              ),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(dialogContext, true);
                },
                icon: const Icon(Icons.restore),
                label: const Text('Restore'),
              ),
            ],
          );
        },
      );

      if (confirmed != true) {
        return;
      }

      await _applyBackup(backup, importedTasks);
    } on FormatException {
      _showMessage('Clipboard does not contain valid backup JSON.');
    } catch (_) {
      _showMessage('Backup restore failed.');
    }
  }

  Future<void> _applyBackup(
    Map<String, dynamic> backup,
    List<TaskModel> importedTasks,
  ) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await NotificationService.cancelAll();

    // ==========================================================
    // CUSTOM CATEGORIES
    // ==========================================================

    final List<String> customCategories = _readStringList(
      backup['customCategories'],
    );

    await prefs.setStringList(_customCategoriesKey, customCategories);

    // ==========================================================
    // TASK PREFERENCES
    // ==========================================================

    final dynamic rawPreferences = backup['taskPreferences'];

    if (rawPreferences is Map) {
      final Map<String, dynamic> preferences = Map<String, dynamic>.from(
        rawPreferences,
      );

      final String dateFilter = preferences['dateFilter']?.toString() ?? 'All';

      final String statusFilter =
          preferences['statusFilter']?.toString() ?? 'All';

      final String priorityFilter =
          preferences['priorityFilter']?.toString() ?? 'All';

      final String categoryFilter =
          preferences['categoryFilter']?.toString() ?? 'All';

      final String repeatFilter =
          preferences['repeatFilter']?.toString() ?? 'All';

      final String sort = preferences['sort']?.toString() ?? 'Earliest Due';

      await prefs.setString(
        _dateFilterKey,
        _dateFilters.contains(dateFilter) ? dateFilter : 'All',
      );

      await prefs.setString(
        _statusFilterKey,
        _statusFilters.contains(statusFilter) ? statusFilter : 'All',
      );

      await prefs.setString(
        _priorityFilterKey,
        _priorityFilters.contains(priorityFilter) ? priorityFilter : 'All',
      );

      await prefs.setString(_categoryFilterKey, categoryFilter);

      await prefs.setString(
        _repeatFilterKey,
        _repeatFilters.contains(repeatFilter) ? repeatFilter : 'All',
      );

      await prefs.setString(
        _sortKey,
        _sortOptions.contains(sort) ? sort : 'Earliest Due',
      );

      await prefs.setBool(_pinnedOnlyKey, preferences['pinnedOnly'] == true);

      await prefs.setBool(_groupedViewKey, preferences['groupedView'] == true);

      final List<String> collapsed = _readStringList(
        preferences['collapsedGroups'],
      ).where((group) => _groupNames.contains(group)).toList();

      await prefs.setStringList(_collapsedGroupsKey, collapsed);

      final dynamic rawSavedViews = preferences['savedViews'];

      final List<String> encodedViews = [];

      if (rawSavedViews is List) {
        for (final dynamic rawView in rawSavedViews) {
          if (rawView is Map) {
            encodedViews.add(jsonEncode(Map<String, dynamic>.from(rawView)));
          }
        }
      }

      await prefs.setStringList(_savedViewsKey, encodedViews);
    }

    // ==========================================================
    // REMINDER SETTINGS
    // ==========================================================

    final dynamic rawReminders = backup['reminders'];

    if (rawReminders is Map) {
      final Map<String, dynamic> reminders = Map<String, dynamic>.from(
        rawReminders,
      );

      final dynamic enabled = reminders['notificationsEnabled'];

      final dynamic sound = reminders['soundEnabled'];

      final dynamic reminderMinutes = reminders['reminderBeforeMinutes'];

      if (enabled is bool) {
        await NotificationService.setNotificationsEnabled(enabled);
      }

      if (sound is bool) {
        await NotificationService.setSoundEnabled(sound);
      }

      if (reminderMinutes is int &&
          const [5, 10, 15, 30].contains(reminderMinutes)) {
        await NotificationService.setReminderBeforeMinutes(reminderMinutes);
      }
    }

    // ==========================================================
    // TASKS
    // ==========================================================

    taskList
      ..clear()
      ..addAll(importedTasks);

    await TaskStorage.saveTasks();

    await NotificationService.restoreFuturePendingReminders();

    await _loadData();

    if (!mounted) {
      return;
    }

    Navigator.of(context).pop();

    _showMessage(
      '${importedTasks.length} ${importedTasks.length == 1 ? 'task' : 'tasks'} restored successfully.',
    );
  }

  Future<void> _openBackupSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Backup & Restore',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 5),

                const Text(
                  'Backup tasks, custom categories, saved views, filters and reminder settings.',
                  style: TextStyle(color: Colors.grey),
                ),

                const SizedBox(height: 18),

                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 45,
                    height: 45,
                    decoration: BoxDecoration(
                      color: const Color(0xFF2456DF).withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.content_copy_outlined,
                      color: Color(0xFF2456DF),
                    ),
                  ),
                  title: const Text(
                    'Export Backup',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${taskList.length} ${taskList.length == 1 ? 'task' : 'tasks'} • Copy JSON to clipboard',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _exportBackupToClipboard,
                ),

                const Divider(),

                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 45,
                    height: 45,
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(Icons.restore, color: Colors.green),
                  ),
                  title: const Text(
                    'Import Backup',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Restore JSON currently copied to clipboard',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _importBackupFromClipboard,
                ),

                const SizedBox(height: 10),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, size: 18, color: Colors.orange),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Keep exported JSON private. Import replaces the current task list. Profile and theme are not replaced.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // COLLAPSIBLE GROUPS
  // ============================================================

  bool _isGroupCollapsed(String group) {
    return _collapsedGroups.contains(group);
  }

  Future<void> _toggleGroup(String group) async {
    setState(() {
      if (_collapsedGroups.contains(group)) {
        _collapsedGroups.remove(group);
      } else {
        _collapsedGroups.add(group);
      }
    });

    await _savePreferences();
  }

  Future<void> _collapseAllGroups() async {
    setState(() {
      _collapsedGroups
        ..clear()
        ..addAll(_groupNames);
    });

    await _savePreferences();
  }

  Future<void> _expandAllGroups() async {
    setState(() {
      _collapsedGroups.clear();
    });

    await _savePreferences();
  }

  // ============================================================
  // SMART VIEWS
  // ============================================================

  Future<void> _persistSavedViews() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final List<String> encoded = savedViews.map((view) {
      return jsonEncode(view.toJson());
    }).toList();

    await prefs.setStringList(_savedViewsKey, encoded);
  }

  Future<void> _saveCurrentView() async {
    final TextEditingController controller = TextEditingController();

    final String? name = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.bookmark_add_outlined),
          title: const Text('Save Smart View'),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 30,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'View name',
              hintText: 'Example: Urgent Work',
              prefixIcon: Icon(Icons.label_outline),
            ),
            onSubmitted: (value) {
              final String trimmed = value.trim();

              if (trimmed.isNotEmpty) {
                Navigator.pop(dialogContext, trimmed);
              }
            },
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: () {
                final String trimmed = controller.text.trim();

                if (trimmed.isEmpty) {
                  return;
                }

                Navigator.pop(dialogContext, trimmed);
              },
              icon: const Icon(Icons.save_outlined),
              label: const Text('Save'),
            ),
          ],
        );
      },
    );

    controller.dispose();

    if (name == null || name.trim().isEmpty || !mounted) {
      return;
    }

    final _SavedTaskView newView = _SavedTaskView(
      name: name.trim(),
      dateFilter: selectedDateFilter,
      statusFilter: selectedStatusFilter,
      priorityFilter: selectedPriorityFilter,
      categoryFilter: selectedCategoryFilter,
      repeatFilter: selectedRepeatFilter,
      sort: selectedSort,
      pinnedOnly: pinnedOnly,
      groupedView: groupedView,
      collapsedGroups: _collapsedGroups.toList(),
    );

    final int existingIndex = savedViews.indexWhere(
      (view) => view.name.toLowerCase() == newView.name.toLowerCase(),
    );

    if (existingIndex >= 0) {
      final bool? overwrite = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Replace Saved View?'),
            content: Text(
              '"${newView.name}" already exists. Replace it with the current view?',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext, false);
                },
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.pop(dialogContext, true);
                },
                child: const Text('Replace'),
              ),
            ],
          );
        },
      );

      if (overwrite != true || !mounted) {
        return;
      }

      setState(() {
        savedViews[existingIndex] = newView;
      });

      await _persistSavedViews();

      _showMessage('"${newView.name}" updated.');

      return;
    }

    setState(() {
      savedViews.add(newView);
    });

    await _persistSavedViews();

    _showMessage('"${newView.name}" saved.');
  }

  Future<void> _applySavedView(_SavedTaskView view) async {
    String category = view.categoryFilter;

    if (category != 'All') {
      final bool exists = availableCategories.any(
        (item) => item.toLowerCase() == category.toLowerCase(),
      );

      if (!exists) {
        category = 'All';
      }
    }

    final Set<String> validCollapsed = view.collapsedGroups
        .where((group) => _groupNames.contains(group))
        .toSet();

    setState(() {
      selectedDateFilter = _dateFilters.contains(view.dateFilter)
          ? view.dateFilter
          : 'All';

      selectedStatusFilter = _statusFilters.contains(view.statusFilter)
          ? view.statusFilter
          : 'All';

      selectedPriorityFilter = _priorityFilters.contains(view.priorityFilter)
          ? view.priorityFilter
          : 'All';

      selectedCategoryFilter = category;

      selectedRepeatFilter = _repeatFilters.contains(view.repeatFilter)
          ? view.repeatFilter
          : 'All';

      selectedSort = _sortOptions.contains(view.sort)
          ? view.sort
          : 'Earliest Due';

      pinnedOnly = view.pinnedOnly;

      groupedView = view.groupedView;

      _collapsedGroups
        ..clear()
        ..addAll(validCollapsed);
    });

    await _savePreferences();

    if (!mounted) {
      return;
    }

    _showMessage('"${view.name}" applied.');
  }

  Future<void> _deleteSavedView(_SavedTaskView view) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.delete_outline, color: Colors.red),
          title: const Text('Delete Saved View?'),
          content: Text('Delete "${view.name}"?'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    setState(() {
      savedViews.removeWhere(
        (item) => item.name.toLowerCase() == view.name.toLowerCase(),
      );
    });

    await _persistSavedViews();

    if (!mounted) {
      return;
    }

    _showMessage('"${view.name}" deleted.');
  }

  Future<void> _openSavedViews() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.75,
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 12, 12),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Saved Smart Views',
                                  style: TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                SizedBox(height: 3),
                                Text(
                                  'Apply saved filters, sort and layout instantly.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () async {
                              Navigator.pop(sheetContext);

                              await _saveCurrentView();
                            },
                            icon: const Icon(Icons.bookmark_add_outlined),
                          ),
                        ],
                      ),
                    ),

                    const Divider(height: 1),

                    if (savedViews.isEmpty)
                      const Expanded(
                        child: Center(child: Text('No saved views yet.')),
                      )
                    else
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.all(12),
                          itemCount: savedViews.length,
                          separatorBuilder: (context, index) =>
                              const SizedBox(height: 4),
                          itemBuilder: (context, index) {
                            final _SavedTaskView view = savedViews[index];

                            return Card(
                              child: ListTile(
                                leading: CircleAvatar(
                                  child: Icon(
                                    view.groupedView
                                        ? Icons.view_agenda_outlined
                                        : Icons.view_list_outlined,
                                  ),
                                ),
                                title: Text(view.name),
                                subtitle: Text(
                                  view.summary,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onTap: () {
                                  Navigator.pop(sheetContext);

                                  _applySavedView(view);
                                },
                                trailing: PopupMenuButton<String>(
                                  onSelected: (value) async {
                                    if (value == 'apply') {
                                      Navigator.pop(sheetContext);

                                      await _applySavedView(view);
                                    }

                                    if (value == 'delete') {
                                      await _deleteSavedView(view);

                                      setSheetState(() {});
                                    }
                                  },
                                  itemBuilder: (context) => const [
                                    PopupMenuItem(
                                      value: 'apply',
                                      child: Text('Apply'),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text(
                                        'Delete',
                                        style: TextStyle(color: Colors.red),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ============================================================
  // DATE/TIME
  // ============================================================

  DateTime _dateOnly(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  bool _sameDay(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  bool _isToday(TaskModel task) {
    return _sameDay(task.date, DateTime.now());
  }

  bool _isTomorrow(TaskModel task) {
    final DateTime tomorrow = _dateOnly(
      DateTime.now(),
    ).add(const Duration(days: 1));

    return _sameDay(task.date, tomorrow);
  }

  bool _isCompletedToday(TaskModel task) {
    if (!task.completed || task.completedAt == null) {
      return false;
    }

    return _sameDay(task.completedAt!, DateTime.now());
  }

  TimeOfDay _parseTime(String value) {
    try {
      final String time = value.trim();

      if (time.toUpperCase().contains('AM') ||
          time.toUpperCase().contains('PM')) {
        final List<String> parts = time.split(' ');

        if (parts.length < 2) {
          return TimeOfDay.now();
        }

        final List<String> pieces = parts[0].split(':');

        if (pieces.length < 2) {
          return TimeOfDay.now();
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

        return TimeOfDay(hour: hour, minute: minute);
      }

      final List<String> pieces = time.split(':');

      if (pieces.length < 2) {
        return TimeOfDay.now();
      }

      return TimeOfDay(
        hour: int.parse(pieces[0]),
        minute: int.parse(pieces[1]),
      );
    } catch (_) {
      return TimeOfDay.now();
    }
  }

  DateTime _dueDateTime(TaskModel task) {
    final TimeOfDay time = _parseTime(task.time);

    return DateTime(
      task.date.year,
      task.date.month,
      task.date.day,
      time.hour,
      time.minute,
    );
  }

  bool _isOverdue(TaskModel task) {
    if (task.completed) {
      return false;
    }

    return _dueDateTime(task).isBefore(DateTime.now());
  }

  bool _isDueSoon(TaskModel task) {
    if (task.completed) {
      return false;
    }

    final DateTime now = DateTime.now();

    final DateTime due = _dueDateTime(task);

    if (!due.isAfter(now)) {
      return false;
    }

    return due.difference(now) <= _dueSoonDuration;
  }

  bool _isDueToday(TaskModel task) {
    return !task.completed && _isToday(task) && !_isOverdue(task);
  }

  String _dueSoonText(TaskModel task) {
    final int minutes = _dueDateTime(task).difference(DateTime.now()).inMinutes;

    if (minutes <= 0) {
      return 'Due now';
    }

    if (minutes == 1) {
      return 'Due in 1 min';
    }

    if (minutes < 60) {
      return 'Due in $minutes mins';
    }

    return 'Due in 1 hour';
  }

  bool _isRecurring(TaskModel task) {
    return task.repeat == 'Daily' ||
        task.repeat == 'Weekly' ||
        task.repeat == 'Monthly';
  }

  // ============================================================
  // GROUPS
  // ============================================================

  String _groupForTask(TaskModel task) {
    if (task.completed) {
      return 'Completed';
    }

    if (_isOverdue(task)) {
      return 'Overdue';
    }

    if (_isToday(task)) {
      return 'Today';
    }

    if (_isTomorrow(task)) {
      return 'Tomorrow';
    }

    return 'Upcoming';
  }

  List<_TaskGroup> _createTaskGroups(List<TaskModel> tasks) {
    final Map<String, List<TaskModel>> grouped = {
      for (final String name in _groupNames) name: <TaskModel>[],
    };

    for (final TaskModel task in tasks) {
      grouped[_groupForTask(task)]!.add(task);
    }

    final List<_TaskGroup> result = [];

    for (final String name in _groupNames) {
      final List<TaskModel> values = grouped[name]!;

      if (values.isEmpty) {
        continue;
      }

      result.add(_TaskGroup(name: name, tasks: values));
    }

    return result;
  }

  Color _groupColor(String group) {
    switch (group) {
      case 'Overdue':
        return Colors.red;

      case 'Today':
        return const Color(0xFF2456DF);

      case 'Tomorrow':
        return const Color(0xFF7B3FE4);

      case 'Upcoming':
        return const Color(0xFF00897B);

      case 'Completed':
        return const Color(0xFF087A55);

      default:
        return Colors.blueGrey;
    }
  }

  IconData _groupIcon(String group) {
    switch (group) {
      case 'Overdue':
        return Icons.warning_amber_rounded;

      case 'Today':
        return Icons.today_outlined;

      case 'Tomorrow':
        return Icons.event_outlined;

      case 'Upcoming':
        return Icons.upcoming_outlined;

      case 'Completed':
        return Icons.task_alt;

      default:
        return Icons.list;
    }
  }

  Widget _groupHeader(_TaskGroup group) {
    final Color color = _groupColor(group.name);

    final bool collapsed = _isGroupCollapsed(group.name);

    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 6, 0, 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            _toggleGroup(group.name);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: color.withValues(alpha: 0.12)),
            ),
            child: Row(
              children: [
                Icon(_groupIcon(group.name), color: color),

                const SizedBox(width: 9),

                Expanded(
                  child: Text(
                    group.name,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                ),

                Text(
                  '${group.tasks.length}',
                  style: TextStyle(color: color, fontWeight: FontWeight.bold),
                ),

                const SizedBox(width: 7),

                Icon(
                  collapsed ? Icons.chevron_right : Icons.expand_more,
                  color: color,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildGroupedTasks(List<TaskModel> tasks) {
    final List<_TaskGroup> groups = _createTaskGroups(tasks);

    final List<Widget> widgets = [];

    for (final _TaskGroup group in groups) {
      widgets.add(_groupHeader(group));

      if (!_isGroupCollapsed(group.name)) {
        for (final TaskModel task in group.tasks) {
          widgets.add(_swipeTaskCard(task));
        }
      }
    }

    return widgets;
  }

  // ============================================================
  // REMINDERS
  // ============================================================

  Future<void> _restoreReminder(TaskModel task) async {
    if (task.completed) {
      return;
    }

    final DateTime due = _dueDateTime(task);

    if (!due.isAfter(DateTime.now())) {
      return;
    }

    await NotificationService.scheduleTaskReminder(
      id: task.notificationId,
      title: task.title,
      description: task.description,
      scheduledDateTime: due,
    );
  }

  // ============================================================
  // DUPLICATE
  // ============================================================

  TaskModel _createDuplicate(TaskModel source) {
    final Map<String, dynamic> json = Map<String, dynamic>.from(
      source.toJson(),
    );

    json['completed'] = false;
    json['completedAt'] = null;
    json['notificationId'] = null;

    json['generatedNextNotificationId'] = null;

    TaskModel duplicate = TaskModel.fromJson(json);

    int attempts = 0;

    while (taskList.any(
          (task) => task.notificationId == duplicate.notificationId,
        ) &&
        attempts < 20) {
      json['notificationId'] = null;

      duplicate = TaskModel.fromJson(json);

      attempts++;
    }

    return duplicate;
  }

  Future<void> _duplicateTask(TaskModel source) async {
    final TaskModel duplicate = _createDuplicate(source);

    final int sourceIndex = taskList.indexOf(source);

    int index = sourceIndex + 1;

    if (index < 0 || index > taskList.length) {
      index = taskList.length;
    }

    taskList.insert(index, duplicate);

    await TaskStorage.saveTasks();

    await _restoreReminder(duplicate);

    if (!mounted) {
      return;
    }

    setState(() {});

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('"${source.title}" duplicated'),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () {
            _undoCreatedDuplicates([duplicate]);
          },
        ),
      ),
    );
  }

  Future<void> _bulkDuplicate() async {
    final List<TaskModel> selected = _selectedTasks();

    final List<TaskModel> copies = [];

    for (final TaskModel source in selected) {
      final TaskModel copy = _createDuplicate(source);

      copies.add(copy);
      taskList.add(copy);
    }

    await TaskStorage.saveTasks();

    for (final TaskModel task in copies) {
      await _restoreReminder(task);
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _selectedTaskIds.clear();
    });

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${copies.length} ${copies.length == 1 ? 'task' : 'tasks'} duplicated',
        ),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () {
            _undoCreatedDuplicates(copies);
          },
        ),
      ),
    );
  }

  Future<void> _undoCreatedDuplicates(List<TaskModel> duplicates) async {
    final Set<int> ids = duplicates.map((task) => task.notificationId).toSet();

    for (final TaskModel task in duplicates) {
      await NotificationService.cancelNotification(task.notificationId);
    }

    taskList.removeWhere((task) => ids.contains(task.notificationId));

    await TaskStorage.saveTasks();

    if (!mounted) {
      return;
    }

    setState(() {});
  }

  // ============================================================
  // SELECTION
  // ============================================================

  bool _isSelected(TaskModel task) {
    return _selectedTaskIds.contains(task.notificationId);
  }

  void _toggleSelection(TaskModel task) {
    setState(() {
      if (_selectedTaskIds.contains(task.notificationId)) {
        _selectedTaskIds.remove(task.notificationId);
      } else {
        _selectedTaskIds.add(task.notificationId);
      }
    });
  }

  void _clearSelection() {
    setState(() {
      _selectedTaskIds.clear();
    });
  }

  List<TaskModel> _selectedTasks() {
    return taskList
        .where((task) => _selectedTaskIds.contains(task.notificationId))
        .toList();
  }

  void _selectAllVisible(List<TaskModel> tasks) {
    final bool allSelected =
        tasks.isNotEmpty &&
        tasks.every((task) => _selectedTaskIds.contains(task.notificationId));

    setState(() {
      if (allSelected) {
        for (final TaskModel task in tasks) {
          _selectedTaskIds.remove(task.notificationId);
        }
      } else {
        for (final TaskModel task in tasks) {
          _selectedTaskIds.add(task.notificationId);
        }
      }
    });
  }

  // ============================================================
  // COMPLETE
  // ============================================================

  Future<void> _completeTask(TaskModel task) async {
    if (task.completed) {
      return;
    }

    task.completed = true;
    task.completedAt = DateTime.now();

    await NotificationService.cancelNotification(task.notificationId);

    await TaskStorage.saveTasks();

    if (!mounted) {
      return;
    }

    setState(() {});

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('"${task.title}" completed'),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () {
            _markTaskPending(task);
          },
        ),
      ),
    );
  }

  Future<void> _markTaskPending(TaskModel task) async {
    task.completed = false;
    task.completedAt = null;

    await TaskStorage.saveTasks();

    await _restoreReminder(task);

    if (!mounted) {
      return;
    }

    setState(() {});
  }

  Future<void> _toggleComplete(TaskModel task, bool value) async {
    if (value) {
      await _completeTask(task);
    } else {
      await _markTaskPending(task);
    }
  }

  Future<void> _bulkComplete() async {
    final List<TaskModel> selected = _selectedTasks();

    int changed = 0;

    for (final TaskModel task in selected) {
      if (task.completed) {
        continue;
      }

      task.completed = true;
      task.completedAt = DateTime.now();

      changed++;

      await NotificationService.cancelNotification(task.notificationId);
    }

    await TaskStorage.saveTasks();

    if (!mounted) {
      return;
    }

    setState(() {
      _selectedTaskIds.clear();
    });

    _showMessage('$changed ${changed == 1 ? 'task' : 'tasks'} completed.');
  }

  Future<void> _bulkPending() async {
    final List<TaskModel> selected = _selectedTasks();

    int changed = 0;

    for (final TaskModel task in selected) {
      if (!task.completed) {
        continue;
      }

      task.completed = false;
      task.completedAt = null;

      changed++;
    }

    await TaskStorage.saveTasks();

    for (final TaskModel task in selected) {
      if (!task.completed) {
        await _restoreReminder(task);
      }
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _selectedTaskIds.clear();
    });

    _showMessage('$changed ${changed == 1 ? 'task' : 'tasks'} marked Pending.');
  }

  // ============================================================
  // PIN
  // ============================================================

  Future<void> _togglePin(TaskModel task) async {
    final bool previous = task.pinned;

    task.pinned = !task.pinned;

    await TaskStorage.saveTasks();

    if (!mounted) {
      return;
    }

    setState(() {});

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          task.pinned ? '"${task.title}" pinned' : '"${task.title}" unpinned',
        ),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () async {
            task.pinned = previous;

            await TaskStorage.saveTasks();

            if (mounted) {
              setState(() {});
            }
          },
        ),
      ),
    );
  }

  Future<void> _bulkTogglePin() async {
    final List<TaskModel> selected = _selectedTasks();

    final bool allPinned =
        selected.isNotEmpty && selected.every((task) => task.pinned);

    final bool value = !allPinned;

    for (final TaskModel task in selected) {
      task.pinned = value;
    }

    await TaskStorage.saveTasks();

    if (!mounted) {
      return;
    }

    setState(() {
      _selectedTaskIds.clear();
    });
  }

  // ============================================================
  // PRIORITY BULK
  // ============================================================

  Future<void> _bulkChangePriority() async {
    final List<TaskModel> selected = _selectedTasks();

    final String? priority = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ListTile(
                title: Text(
                  'Change Priority',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
                ),
              ),
              ListTile(
                title: const Text('High'),
                onTap: () {
                  Navigator.pop(sheetContext, 'High');
                },
              ),
              ListTile(
                title: const Text('Medium'),
                onTap: () {
                  Navigator.pop(sheetContext, 'Medium');
                },
              ),
              ListTile(
                title: const Text('Low'),
                onTap: () {
                  Navigator.pop(sheetContext, 'Low');
                },
              ),
            ],
          ),
        );
      },
    );

    if (priority == null) {
      return;
    }

    for (final TaskModel task in selected) {
      task.priority = priority;
    }

    await TaskStorage.saveTasks();

    if (!mounted) {
      return;
    }

    setState(() {
      _selectedTaskIds.clear();
    });
  }

  Future<void> _bulkChangeCategory() async {
    await _refreshCategories();

    if (!mounted) {
      return;
    }

    final String? category = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(
                title: Text(
                  'Change Category',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
                ),
              ),
              ...availableCategories.map(
                (category) => ListTile(
                  title: Text(category),
                  onTap: () {
                    Navigator.pop(sheetContext, category);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );

    if (category == null) {
      return;
    }

    for (final TaskModel task in _selectedTasks()) {
      task.category = category;
    }

    await TaskStorage.saveTasks();

    if (!mounted) {
      return;
    }

    setState(() {
      _selectedTaskIds.clear();
    });
  }

  // ============================================================
  // RESCHEDULE
  // ============================================================
  // ============================================================
  // RESCHEDULE
  // ============================================================

  Future<void> _showRescheduleOptions(TaskModel task) async {
    if (task.completed) {
      return;
    }

    final String? action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.timer_outlined),
                title: const Text('+1 Hour'),
                onTap: () {
                  Navigator.pop(sheetContext, 'hour');
                },
              ),
              ListTile(
                leading: const Icon(Icons.today_outlined),
                title: const Text('Tomorrow'),
                onTap: () {
                  Navigator.pop(sheetContext, 'tomorrow');
                },
              ),
              ListTile(
                leading: const Icon(Icons.date_range_outlined),
                title: const Text('Next Week'),
                onTap: () {
                  Navigator.pop(sheetContext, 'week');
                },
              ),
            ],
          ),
        );
      },
    );

    if (action == null || !mounted) {
      return;
    }

    final DateTime oldDue = _dueDateTime(task);

    DateTime newDue;

    if (action == 'hour') {
      newDue = DateTime.now().add(const Duration(hours: 1));
    } else if (action == 'tomorrow') {
      final DateTime tomorrow = _dateOnly(
        DateTime.now(),
      ).add(const Duration(days: 1));

      newDue = DateTime(
        tomorrow.year,
        tomorrow.month,
        tomorrow.day,
        oldDue.hour,
        oldDue.minute,
      );
    } else {
      final DateTime date = _dateOnly(
        DateTime.now(),
      ).add(const Duration(days: 7));

      newDue = DateTime(
        date.year,
        date.month,
        date.day,
        oldDue.hour,
        oldDue.minute,
      );
    }

    final String formattedTime = TimeOfDay.fromDateTime(newDue).format(context);

    await NotificationService.cancelNotification(task.notificationId);

    task.date = DateTime(newDue.year, newDue.month, newDue.day);

    task.time = formattedTime;

    await TaskStorage.saveTasks();

    await _restoreReminder(task);

    if (!mounted) {
      return;
    }

    setState(() {});
  }

  Future<void> _bulkReschedule() async {
    final List<TaskModel> selected = _selectedTasks()
        .where((task) => !task.completed)
        .toList();

    if (selected.isEmpty) {
      return;
    }

    final DateTime tomorrow = _dateOnly(
      DateTime.now(),
    ).add(const Duration(days: 1));

    for (final TaskModel task in selected) {
      await NotificationService.cancelNotification(task.notificationId);

      task.date = tomorrow;
    }

    await TaskStorage.saveTasks();

    for (final TaskModel task in selected) {
      await _restoreReminder(task);
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _selectedTaskIds.clear();
    });

    _showMessage(
      '${selected.length} ${selected.length == 1 ? 'task' : 'tasks'} moved to tomorrow.',
    );
  }

  // ============================================================
  // DELETE
  // ============================================================

  // ============================================================
  // DELETE
  // ============================================================

  Future<bool> _confirmDeleteTask(TaskModel task) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete Task?'),
          content: Text('Delete "${task.title}"?'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    return confirmed == true;
  }

  Future<void> _deleteTask(TaskModel task) async {
    final bool confirmed = await _confirmDeleteTask(task);

    if (!confirmed) {
      return;
    }

    await _performDelete(task);
  }

  Future<void> _performDelete(TaskModel task) async {
    final int index = taskList.indexOf(task);

    if (index < 0) {
      return;
    }

    taskList.remove(task);

    await NotificationService.cancelNotification(task.notificationId);

    await TaskStorage.saveTasks();

    if (!mounted) {
      return;
    }

    setState(() {});

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('"${task.title}" deleted'),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () async {
            int restoreIndex = index;

            if (restoreIndex > taskList.length) {
              restoreIndex = taskList.length;
            }

            taskList.insert(restoreIndex, task);

            await TaskStorage.saveTasks();

            await _restoreReminder(task);

            if (mounted) {
              setState(() {});
            }
          },
        ),
      ),
    );
  }

  Future<void> _bulkDelete() async {
    final List<TaskModel> selected = _selectedTasks();

    if (selected.isEmpty) {
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('Delete ${selected.length} Tasks?'),
          content: const Text('Selected tasks will be removed.'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    final Set<int> ids = selected.map((task) => task.notificationId).toSet();

    for (final TaskModel task in selected) {
      await NotificationService.cancelNotification(task.notificationId);
    }

    taskList.removeWhere((task) => ids.contains(task.notificationId));

    await TaskStorage.saveTasks();

    if (!mounted) {
      return;
    }

    setState(() {
      _selectedTaskIds.clear();
    });
  }

  // ============================================================
  // BULK HANDLER
  // ============================================================

  void _handleBulkAction(String action) {
    switch (action) {
      case 'complete':
        _bulkComplete();
        break;

      case 'pending':
        _bulkPending();
        break;

      case 'duplicate':
        _bulkDuplicate();
        break;

      case 'reschedule':
        _bulkReschedule();
        break;

      case 'priority':
        _bulkChangePriority();
        break;

      case 'category':
        _bulkChangeCategory();
        break;

      case 'pin':
        _bulkTogglePin();
        break;

      case 'delete':
        _bulkDelete();
        break;
    }
  }

  // ============================================================
  // SORT
  // ============================================================

  int _priorityValue(String priority) {
    switch (priority.toLowerCase()) {
      case 'high':
        return 3;

      case 'medium':
        return 2;

      default:
        return 1;
    }
  }

  int _normalSortCompare(TaskModel first, TaskModel second) {
    switch (selectedSort) {
      case 'Latest Due':
        return _dueDateTime(second).compareTo(_dueDateTime(first));

      case 'High Priority':
        final int compare = _priorityValue(
          second.priority,
        ).compareTo(_priorityValue(first.priority));

        if (compare != 0) {
          return compare;
        }

        return _dueDateTime(first).compareTo(_dueDateTime(second));

      case 'A-Z':
        return first.title.toLowerCase().compareTo(second.title.toLowerCase());

      default:
        return _dueDateTime(first).compareTo(_dueDateTime(second));
    }
  }

  void _sortTasks(List<TaskModel> tasks) {
    tasks.sort((first, second) {
      if (first.pinned && !second.pinned) {
        return -1;
      }

      if (!first.pinned && second.pinned) {
        return 1;
      }

      return _normalSortCompare(first, second);
    });
  }

  // ============================================================
  // FILTER
  // ============================================================

  List<TaskModel> _filteredTasks() {
    final String query = searchText.trim().toLowerCase();

    final List<TaskModel> result = taskList.where((task) {
      if (query.isNotEmpty &&
          !task.title.toLowerCase().contains(query) &&
          !task.description.toLowerCase().contains(query) &&
          !task.category.toLowerCase().contains(query)) {
        return false;
      }

      if (pinnedOnly && !task.pinned) {
        return false;
      }

      if (selectedDateFilter == 'Today' && !_isToday(task)) {
        return false;
      }

      if (selectedDateFilter == 'Tomorrow' && !_isTomorrow(task)) {
        return false;
      }

      if (selectedDateFilter == 'Due Soon' && !_isDueSoon(task)) {
        return false;
      }

      if (selectedDateFilter == 'Overdue' && !_isOverdue(task)) {
        return false;
      }

      if (selectedStatusFilter == 'Pending' && task.completed) {
        return false;
      }

      if (selectedStatusFilter == 'Completed' && !task.completed) {
        return false;
      }

      if (selectedStatusFilter == 'Completed Today' &&
          !_isCompletedToday(task)) {
        return false;
      }

      if (selectedPriorityFilter != 'All' &&
          task.priority != selectedPriorityFilter) {
        return false;
      }

      if (selectedCategoryFilter != 'All' &&
          task.category.toLowerCase() != selectedCategoryFilter.toLowerCase()) {
        return false;
      }

      if (selectedRepeatFilter == 'One-time' && _isRecurring(task)) {
        return false;
      }

      if (selectedRepeatFilter != 'All' &&
          selectedRepeatFilter != 'One-time' &&
          task.repeat != selectedRepeatFilter) {
        return false;
      }

      return true;
    }).toList();

    _sortTasks(result);

    return result;
  }

  bool get _hasActiveFilters {
    return selectedDateFilter != 'All' ||
        selectedStatusFilter != 'All' ||
        selectedPriorityFilter != 'All' ||
        selectedCategoryFilter != 'All' ||
        selectedRepeatFilter != 'All' ||
        pinnedOnly;
  }

  Future<void> _clearFilters() async {
    setState(() {
      selectedDateFilter = 'All';
      selectedStatusFilter = 'All';
      selectedPriorityFilter = 'All';
      selectedCategoryFilter = 'All';
      selectedRepeatFilter = 'All';
      pinnedOnly = false;
    });

    await _savePreferences();
  }

  // ============================================================
  // UI
  // ============================================================

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Color _categoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'work':
        return const Color(0xFF2456DF);

      case 'study':
        return const Color(0xFF7B3FE4);

      case 'personal':
        return const Color(0xFF00897B);

      default:
        return Colors.blueGrey;
    }
  }

  Color _priorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'high':
        return Colors.red;

      case 'medium':
        return Colors.orange;

      default:
        return Colors.green;
    }
  }

  Widget _badge({required String text, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _filterSection({
    required String title,
    required List<String> values,
    required String selectedValue,
    required ValueChanged<String> onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),

        const SizedBox(height: 7),

        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: values.map((value) {
            return ChoiceChip(
              label: Text(value),
              selected: selectedValue == value,
              onSelected: (_) {
                onTap(value);
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  // ============================================================
  // DETAILS
  // ============================================================

  Future<void> _openTaskDetails(TaskModel task) async {
    await Navigator.pushNamed(context, '/task-details', arguments: task);

    await _refreshCategories();

    if (mounted) {
      setState(() {});
    }
  }

  // ============================================================
  // SWIPE
  // ============================================================

  Widget _swipeTaskCard(TaskModel task) {
    if (_selectionMode) {
      return _taskCard(task);
    }

    return Dismissible(
      key: ValueKey('task-${task.notificationId}'),
      direction: DismissDirection.horizontal,
      background: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.only(left: 22),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: task.completed ? Colors.blue : Colors.green,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(
          task.completed ? Icons.pending_actions : Icons.check,
          color: Colors.white,
        ),
      ),
      secondaryBackground: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.only(right: 22),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: Colors.red,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          await _toggleComplete(task, !task.completed);

          return false;
        }

        return _confirmDeleteTask(task);
      },
      onDismissed: (_) {
        _performDelete(task);
      },
      child: _taskCard(task),
    );
  }

  Widget _taskCard(TaskModel task) {
    final bool selected = _isSelected(task);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: selected ? Theme.of(context).colorScheme.primaryContainer : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          if (_selectionMode) {
            _toggleSelection(task);
          } else {
            _openTaskDetails(task);
          }
        },
        onLongPress: () {
          _toggleSelection(task);
        },
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              Checkbox(
                value: _selectionMode ? selected : task.completed,
                onChanged: (value) {
                  if (_selectionMode) {
                    _toggleSelection(task);
                  } else if (value != null) {
                    _toggleComplete(task, value);
                  }
                },
              ),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (task.pinned) ...[
                          const Icon(
                            Icons.push_pin,
                            size: 15,
                            color: Colors.orange,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Expanded(
                          child: Text(
                            task.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                              decoration: task.completed
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ),
                      ],
                    ),

                    if (task.description.trim().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        task.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ],

                    const SizedBox(height: 7),

                    Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        _badge(
                          text: task.category,
                          color: _categoryColor(task.category),
                        ),
                        _badge(
                          text: task.priority,
                          color: _priorityColor(task.priority),
                        ),
                        if (_isRecurring(task))
                          _badge(text: task.repeat, color: Colors.purple),
                        if (_isOverdue(task))
                          _badge(text: 'Overdue', color: Colors.red),
                        if (_isDueSoon(task))
                          _badge(
                            text: _dueSoonText(task),
                            color: Colors.orange,
                          ),
                        if (_isDueToday(task) && !_isDueSoon(task))
                          _badge(text: 'Due Today', color: Colors.orange),
                      ],
                    ),

                    const SizedBox(height: 6),

                    Text(
                      '${task.date.day}/${task.date.month}/${task.date.year} • ${task.time}',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),

              if (!_selectionMode)
                PopupMenuButton<String>(
                  onSelected: (value) {
                    switch (value) {
                      case 'reschedule':
                        _showRescheduleOptions(task);
                        break;

                      case 'duplicate':
                        _duplicateTask(task);
                        break;

                      case 'pin':
                        _togglePin(task);
                        break;

                      case 'details':
                        _openTaskDetails(task);
                        break;

                      case 'delete':
                        _deleteTask(task);
                        break;
                    }
                  },
                  itemBuilder: (context) => [
                    if (!task.completed)
                      const PopupMenuItem(
                        value: 'reschedule',
                        child: Text('Reschedule / Snooze'),
                      ),
                    const PopupMenuItem(
                      value: 'duplicate',
                      child: Text('Duplicate Task'),
                    ),
                    PopupMenuItem(
                      value: 'pin',
                      child: Text(task.pinned ? 'Unpin Task' : 'Pin Task'),
                    ),
                    const PopupMenuItem(
                      value: 'details',
                      child: Text('Task Details'),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        'Delete',
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _groupControls() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _collapseAllGroups,
            icon: const Icon(Icons.unfold_less),
            label: const Text('Collapse All'),
          ),
        ),

        const SizedBox(width: 8),

        Expanded(
          child: OutlinedButton.icon(
            onPressed: _expandAllGroups,
            icon: const Icon(Icons.unfold_more),
            label: const Text('Expand All'),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    if (!preferencesLoaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final List<TaskModel> tasks = _filteredTasks();

    final int total = taskList.length;

    final int completed = taskList.where((task) => task.completed).length;

    final double progress = total == 0 ? 0 : completed / total;

    final bool allVisibleSelected =
        tasks.isNotEmpty &&
        tasks.every((task) => _selectedTaskIds.contains(task.notificationId));

    return Scaffold(
      appBar: _selectionMode
          ? AppBar(
              leading: IconButton(
                onPressed: _clearSelection,
                icon: const Icon(Icons.close),
              ),
              title: Text('$_selectedCount selected'),
              actions: [
                IconButton(
                  onPressed: () {
                    _selectAllVisible(tasks);
                  },
                  icon: Icon(
                    allVisibleSelected ? Icons.deselect : Icons.select_all,
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: _handleBulkAction,
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: 'complete',
                      child: Text('Mark Completed'),
                    ),
                    PopupMenuItem(
                      value: 'pending',
                      child: Text('Mark Pending'),
                    ),
                    PopupMenuItem(
                      value: 'duplicate',
                      child: Text('Duplicate Selected'),
                    ),
                    PopupMenuItem(
                      value: 'reschedule',
                      child: Text('Move to Tomorrow'),
                    ),
                    PopupMenuItem(
                      value: 'priority',
                      child: Text('Change Priority'),
                    ),
                    PopupMenuItem(
                      value: 'category',
                      child: Text('Change Category'),
                    ),
                    PopupMenuItem(value: 'pin', child: Text('Pin / Unpin')),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        'Delete Selected',
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
                ),
              ],
            )
          : AppBar(
              title: const Text(
                'Tasks',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              actions: [
                IconButton(
                  tooltip: groupedView ? 'Normal View' : 'Grouped View',
                  onPressed: () async {
                    setState(() {
                      groupedView = !groupedView;
                    });

                    await _savePreferences();
                  },
                  icon: Icon(
                    groupedView
                        ? Icons.view_agenda
                        : Icons.view_agenda_outlined,
                  ),
                ),

                IconButton(
                  tooltip: 'Saved Views',
                  onPressed: _openSavedViews,
                  icon: const Icon(Icons.bookmarks_outlined),
                ),

                // NEW BACKUP BUTTON
                IconButton(
                  tooltip: 'Backup & Restore',
                  onPressed: _openBackupSheet,
                  icon: const Icon(Icons.cloud_sync_outlined),
                ),

                PopupMenuButton<String>(
                  tooltip: 'Sort',
                  onSelected: (value) async {
                    setState(() {
                      selectedSort = value;
                    });

                    await _savePreferences();
                  },
                  itemBuilder: (context) {
                    return _sortOptions
                        .map(
                          (sort) =>
                              PopupMenuItem(value: sort, child: Text(sort)),
                        )
                        .toList();
                  },
                ),
              ],
            ),

      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: TextField(
              controller: searchController,
              onChanged: (value) {
                setState(() {
                  searchText = value;
                });
              },
              decoration: const InputDecoration(
                hintText: 'Search tasks...',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _saveCurrentView,
                        icon: const Icon(Icons.bookmark_add_outlined),
                        label: const Text('Save View'),
                      ),
                    ),

                    const SizedBox(width: 8),

                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _openSavedViews,
                        icon: const Icon(Icons.bookmarks_outlined),
                        label: Text('Saved (${savedViews.length})'),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.view_agenda_outlined),

                      const SizedBox(width: 8),

                      const Expanded(child: Text('Grouped View')),

                      Switch(
                        value: groupedView,
                        onChanged: (value) async {
                          setState(() {
                            groupedView = value;
                          });

                          await _savePreferences();
                        },
                      ),
                    ],
                  ),
                ),

                if (groupedView) ...[
                  const SizedBox(height: 8),
                  _groupControls(),
                ],

                const SizedBox(height: 14),

                ChoiceChip(
                  label: const Text('Pinned Only'),
                  selected: pinnedOnly,
                  onSelected: (value) async {
                    setState(() {
                      pinnedOnly = value;
                    });

                    await _savePreferences();
                  },
                ),

                const SizedBox(height: 14),

                _filterSection(
                  title: 'Date',
                  values: _dateFilters.where((item) => item != 'All').toList(),
                  selectedValue: selectedDateFilter,
                  onTap: (value) async {
                    setState(() {
                      selectedDateFilter = selectedDateFilter == value
                          ? 'All'
                          : value;
                    });

                    await _savePreferences();
                  },
                ),

                const SizedBox(height: 14),

                _filterSection(
                  title: 'Status',
                  values: _statusFilters
                      .where((item) => item != 'All')
                      .toList(),
                  selectedValue: selectedStatusFilter,
                  onTap: (value) async {
                    setState(() {
                      selectedStatusFilter = selectedStatusFilter == value
                          ? 'All'
                          : value;
                    });

                    await _savePreferences();
                  },
                ),

                const SizedBox(height: 14),

                _filterSection(
                  title: 'Priority',
                  values: _priorityFilters
                      .where((item) => item != 'All')
                      .toList(),
                  selectedValue: selectedPriorityFilter,
                  onTap: (value) async {
                    setState(() {
                      selectedPriorityFilter = selectedPriorityFilter == value
                          ? 'All'
                          : value;
                    });

                    await _savePreferences();
                  },
                ),

                const SizedBox(height: 14),

                _filterSection(
                  title: 'Category',
                  values: availableCategories,
                  selectedValue: selectedCategoryFilter,
                  onTap: (value) async {
                    setState(() {
                      selectedCategoryFilter = selectedCategoryFilter == value
                          ? 'All'
                          : value;
                    });

                    await _savePreferences();
                  },
                ),

                const SizedBox(height: 14),

                _filterSection(
                  title: 'Repeat',
                  values: _repeatFilters
                      .where((item) => item != 'All')
                      .toList(),
                  selectedValue: selectedRepeatFilter,
                  onTap: (value) async {
                    setState(() {
                      selectedRepeatFilter = selectedRepeatFilter == value
                          ? 'All'
                          : value;
                    });

                    await _savePreferences();
                  },
                ),

                if (_hasActiveFilters)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _clearFilters,
                      icon: const Icon(Icons.filter_alt_off),
                      label: const Text('Clear Filters'),
                    ),
                  ),

                const SizedBox(height: 10),

                LinearProgressIndicator(
                  value: progress,
                  minHeight: 7,
                  borderRadius: BorderRadius.circular(20),
                ),

                const SizedBox(height: 8),

                Text(
                  '$completed of $total tasks completed',
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),

                const SizedBox(height: 18),

                Row(
                  children: [
                    Expanded(
                      child: Text(
                        groupedView ? 'Grouped Tasks' : 'Tasks',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Text(
                      '${tasks.length}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                if (tasks.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: Text('No matching tasks.')),
                  )
                else if (groupedView)
                  ..._buildGroupedTasks(tasks)
                else
                  ...tasks.map(_swipeTaskCard),
              ],
            ),
          ),
        ],
      ),

      floatingActionButton: _selectionMode
          ? null
          : FloatingActionButton.extended(
              onPressed: () async {
                await Navigator.pushNamed(context, '/add-task');

                await _refreshCategories();

                if (mounted) {
                  setState(() {});
                }
              },
              icon: const Icon(Icons.add),
              label: const Text('Add Task'),
            ),

      bottomNavigationBar: _selectionMode
          ? null
          : BottomNavigationBar(
              currentIndex: 1,
              onTap: (index) {
                if (index == 0) {
                  Navigator.pushReplacementNamed(context, '/home');
                }

                if (index == 2) {
                  Navigator.pushReplacementNamed(context, '/profile');
                }
              },
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.home_outlined),
                  label: 'Home',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.check_box_outlined),
                  label: 'Tasks',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.person_outline),
                  label: 'Profile',
                ),
              ],
            ),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    searchController.dispose();

    super.dispose();
  }
}

// ============================================================
// SAVED SMART VIEW
// ============================================================

class _SavedTaskView {
  final String name;
  final String dateFilter;
  final String statusFilter;
  final String priorityFilter;
  final String categoryFilter;
  final String repeatFilter;
  final String sort;

  final bool pinnedOnly;
  final bool groupedView;

  final List<String> collapsedGroups;

  const _SavedTaskView({
    required this.name,
    required this.dateFilter,
    required this.statusFilter,
    required this.priorityFilter,
    required this.categoryFilter,
    required this.repeatFilter,
    required this.sort,
    required this.pinnedOnly,
    required this.groupedView,
    required this.collapsedGroups,
  });

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'dateFilter': dateFilter,
      'statusFilter': statusFilter,
      'priorityFilter': priorityFilter,
      'categoryFilter': categoryFilter,
      'repeatFilter': repeatFilter,
      'sort': sort,
      'pinnedOnly': pinnedOnly,
      'groupedView': groupedView,
      'collapsedGroups': collapsedGroups,
    };
  }

  factory _SavedTaskView.fromJson(Map<String, dynamic> json) {
    final List<String> collapsed = [];

    if (json['collapsedGroups'] is List) {
      for (final dynamic item in json['collapsedGroups']) {
        if (item != null) {
          collapsed.add(item.toString());
        }
      }
    }

    return _SavedTaskView(
      name: json['name']?.toString() ?? 'Saved View',
      dateFilter: json['dateFilter']?.toString() ?? 'All',
      statusFilter: json['statusFilter']?.toString() ?? 'All',
      priorityFilter: json['priorityFilter']?.toString() ?? 'All',
      categoryFilter: json['categoryFilter']?.toString() ?? 'All',
      repeatFilter: json['repeatFilter']?.toString() ?? 'All',
      sort: json['sort']?.toString() ?? 'Earliest Due',
      pinnedOnly: json['pinnedOnly'] == true,
      groupedView: json['groupedView'] == true,
      collapsedGroups: collapsed,
    );
  }

  String get summary {
    final List<String> parts = [];

    if (pinnedOnly) {
      parts.add('Pinned');
    }

    if (dateFilter != 'All') {
      parts.add(dateFilter);
    }

    if (statusFilter != 'All') {
      parts.add(statusFilter);
    }

    if (priorityFilter != 'All') {
      parts.add(priorityFilter);
    }

    if (categoryFilter != 'All') {
      parts.add(categoryFilter);
    }

    if (repeatFilter != 'All') {
      parts.add(repeatFilter);
    }

    parts.add(groupedView ? 'Grouped' : 'Normal');

    parts.add('Sort: $sort');

    return parts.join(' • ');
  }
}

// ============================================================
// GROUP
// ============================================================

class _TaskGroup {
  final String name;
  final List<TaskModel> tasks;

  const _TaskGroup({required this.name, required this.tasks});
}
