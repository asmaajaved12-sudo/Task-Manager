import 'dart:async';

import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../services/category_storage.dart';
import '../services/notification_service.dart';
import '../services/task_storage.dart';

import 'backup_restore_screen.dart';
import 'category_manager_screen.dart';
import 'focus_mode_screen.dart';
import 'global_search_screen.dart';
import 'task_checklists_screen.dart';
import 'task_templates_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Timer? _refreshTimer;

  List<String> availableCategories = List<String>.from(
    CategoryStorage.defaultCategories,
  );

  static const Duration _dueSoonDuration = Duration(minutes: 60);

  @override
  void initState() {
    super.initState();

    _refreshDashboard();
    _startRefreshTimer();
  }

  void _startRefreshTimer() {
    _refreshTimer?.cancel();

    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) async {
      await _refreshDashboard();
    });
  }

  Future<void> _refreshDashboard() async {
    await _refreshCategories();

    if (!mounted) {
      return;
    }

    setState(() {});
  }

  // ============================================================
  // NAVIGATION
  // ============================================================

  Future<void> _openFocusMode() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const FocusModeScreen()),
    );

    await _refreshDashboard();
  }

  Future<void> _openGlobalSearch() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const GlobalSearchScreen()),
    );

    await _refreshDashboard();
  }

  Future<void> _openBackup() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const BackupRestoreScreen()),
    );

    await _refreshDashboard();
  }

  Future<void> _openCategoryManager() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CategoryManagerScreen()),
    );

    await _refreshDashboard();
  }

  Future<void> _openTemplates() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TaskTemplatesScreen()),
    );

    await _refreshDashboard();
  }

  Future<void> _openChecklists() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TaskChecklistsScreen()),
    );

    await _refreshDashboard();
  }

  Future<void> _openTasks({
    String? dateFilter,
    String? statusFilter,
    String? categoryFilter,
    bool pinnedOnly = false,
    bool clearFilters = false,
  }) async {
    await Navigator.pushNamed(
      context,
      '/tasks',
      arguments: {
        'dateFilter': dateFilter,
        'statusFilter': statusFilter,
        'categoryFilter': categoryFilter,
        'pinnedOnly': pinnedOnly,
        'clearFilters': clearFilters,
      },
    );

    await _refreshDashboard();
  }

  Future<void> _openTaskDetails(TaskModel task) async {
    await Navigator.pushNamed(context, '/task-details', arguments: task);

    await _refreshDashboard();
  }

  Future<void> _addTask() async {
    await Navigator.pushNamed(context, '/add-task');

    await _refreshDashboard();
  }

  // ============================================================
  // CATEGORIES
  // ============================================================

  Future<void> _refreshCategories() async {
    final List<String> categories = await CategoryStorage.getAllCategories();

    for (final TaskModel task in taskList) {
      final String category = task.category.trim();

      if (category.isEmpty) {
        continue;
      }

      final bool exists = categories.any(
        (item) => item.toLowerCase() == category.toLowerCase(),
      );

      if (!exists) {
        categories.add(category);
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
  // DATE/TIME
  // ============================================================

  bool _sameDay(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  TimeOfDay _parseTime(String value) {
    try {
      final String time = value.trim();

      if (time.toUpperCase().contains('AM') ||
          time.toUpperCase().contains('PM')) {
        final List<String> parts = time.split(' ');

        final List<String> clock = parts.first.split(':');

        int hour = int.parse(clock[0]);

        final int minute = int.parse(clock[1]);

        final String period = parts[1].toUpperCase();

        if (period == 'PM' && hour != 12) {
          hour += 12;
        }

        if (period == 'AM' && hour == 12) {
          hour = 0;
        }

        return TimeOfDay(hour: hour, minute: minute);
      }

      final List<String> clock = time.split(':');

      return TimeOfDay(hour: int.parse(clock[0]), minute: int.parse(clock[1]));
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
    return !task.completed && _dueDateTime(task).isBefore(DateTime.now());
  }

  bool _isDueSoon(TaskModel task) {
    if (task.completed) {
      return false;
    }

    final DateTime now = DateTime.now();

    final DateTime due = _dueDateTime(task);

    return due.isAfter(now) && due.difference(now) <= _dueSoonDuration;
  }

  bool _isCompletedToday(TaskModel task) {
    return task.completed &&
        task.completedAt != null &&
        _sameDay(task.completedAt!, DateTime.now());
  }

  // ============================================================
  // IMPORTANT
  // ============================================================

  List<TaskModel> _importantTasks() {
    final List<TaskModel> tasks = taskList.where((task) {
      return !task.completed &&
          (task.pinned ||
              _isOverdue(task) ||
              _isDueSoon(task) ||
              _sameDay(task.date, DateTime.now()));
    }).toList();

    tasks.sort((first, second) {
      if (first.pinned != second.pinned) {
        return first.pinned ? -1 : 1;
      }

      if (_isOverdue(first) != _isOverdue(second)) {
        return _isOverdue(first) ? -1 : 1;
      }

      return _dueDateTime(first).compareTo(_dueDateTime(second));
    });

    return tasks.length > 5 ? tasks.sublist(0, 5) : tasks;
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
            _undoTask(task);
          },
        ),
      ),
    );
  }

  Future<void> _undoTask(TaskModel task) async {
    task.completed = false;
    task.completedAt = null;

    await TaskStorage.saveTasks();

    final DateTime due = _dueDateTime(task);

    if (due.isAfter(DateTime.now())) {
      await NotificationService.scheduleTaskReminder(
        id: task.notificationId,
        title: task.title,
        description: task.description,
        scheduledDateTime: due,
      );
    }

    if (mounted) {
      setState(() {});
    }
  }

  // ============================================================
  // CATEGORY DATA
  // ============================================================

  int _categoryTotal(String category) {
    return taskList
        .where((task) => task.category.toLowerCase() == category.toLowerCase())
        .length;
  }

  int _categoryCompleted(String category) {
    return taskList
        .where(
          (task) =>
              task.category.toLowerCase() == category.toLowerCase() &&
              task.completed,
        )
        .length;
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

  // ============================================================
  // SUMMARY CARD
  // ============================================================

  Widget _summaryCard({
    required String title,
    required int value,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(17),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: color),

                  const Spacer(),

                  Text(
                    '$value',
                    style: TextStyle(
                      color: color,
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 9),

              Text(
                title,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // PROGRESS
  // ============================================================

  Widget _progressCard(int total, int completed) {
    final double progress = total == 0 ? 0 : completed / total;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.donut_large_outlined),

              const SizedBox(width: 8),

              const Expanded(
                child: Text(
                  'Overall Progress',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),

              Text(
                '${(progress * 100).round()}%',
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            borderRadius: BorderRadius.circular(20),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // CATEGORY CARD
  // ============================================================

  Widget _categoryCard(String category) {
    final int total = _categoryTotal(category);

    final int completed = _categoryCompleted(category);

    final double progress = total == 0 ? 0 : completed / total;

    final Color color = _categoryColor(category);

    return InkWell(
      onTap: () {
        _openTasks(categoryFilter: category, clearFilters: true);
      },
      child: Container(
        width: 190,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              category,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),

            const Spacer(),

            Text(
              '$total tasks',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 9),

            LinearProgressIndicator(
              value: progress,
              color: color,
              minHeight: 6,
              borderRadius: BorderRadius.circular(20),
            ),

            const SizedBox(height: 6),

            Text(
              '$completed completed',
              style: const TextStyle(color: Colors.grey, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // QUICK ACTION
  // ============================================================

  Widget _quickAction({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color),

            const SizedBox(height: 6),

            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // TASK CARD
  // ============================================================

  Widget _taskCard(TaskModel task) {
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: ListTile(
        onTap: () {
          _openTaskDetails(task);
        },
        leading: Checkbox(
          value: false,
          onChanged: (value) {
            if (value == true) {
              _completeTask(task);
            }
          },
        ),
        title: Text(
          task.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${task.category} â€¢ ${task.priority} â€¢ ${task.time}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final int total = taskList.length;

    final int completed = taskList.where((task) => task.completed).length;

    final int pending = total - completed;

    final int overdue = taskList.where(_isOverdue).length;

    final int dueSoon = taskList.where(_isDueSoon).length;

    final int doneToday = taskList.where(_isCompletedToday).length;

    final int pinned = taskList.where((task) => task.pinned).length;

    final List<TaskModel> important = _importantTasks();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Task Manager',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),

        actions: [
          // FOCUS MODE
          IconButton(
            tooltip: 'Focus Mode',
            onPressed: _openFocusMode,
            icon: const Icon(Icons.center_focus_strong_outlined),
          ),

          IconButton(
            tooltip: 'Global Search',
            onPressed: _openGlobalSearch,
            icon: const Icon(Icons.search),
          ),

          IconButton(
            tooltip: 'Backup',
            onPressed: _openBackup,
            icon: const Icon(Icons.cloud_sync_outlined),
          ),

          IconButton(
            tooltip: 'Settings',
            onPressed: () async {
              await Navigator.pushNamed(context, '/settings');

              await _refreshDashboard();
            },
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),

      body: RefreshIndicator(
        onRefresh: _refreshDashboard,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
          children: [
            _progressCard(total, completed),

            const SizedBox(height: 14),

            Row(
              children: [
                _summaryCard(
                  title: 'All Tasks',
                  value: total,
                  icon: Icons.list_alt,
                  color: Colors.blue,
                  onTap: () {
                    _openTasks(clearFilters: true);
                  },
                ),

                const SizedBox(width: 9),

                _summaryCard(
                  title: 'Pending',
                  value: pending,
                  icon: Icons.pending_actions,
                  color: Colors.orange,
                  onTap: () {
                    _openTasks(statusFilter: 'Pending', clearFilters: true);
                  },
                ),
              ],
            ),

            const SizedBox(height: 9),

            Row(
              children: [
                _summaryCard(
                  title: 'Overdue',
                  value: overdue,
                  icon: Icons.warning_amber_rounded,
                  color: Colors.red,
                  onTap: () {
                    _openTasks(dateFilter: 'Overdue', clearFilters: true);
                  },
                ),

                const SizedBox(width: 9),

                _summaryCard(
                  title: 'Due Soon',
                  value: dueSoon,
                  icon: Icons.timer_outlined,
                  color: Colors.deepOrange,
                  onTap: () {
                    _openTasks(dateFilter: 'Due Soon', clearFilters: true);
                  },
                ),
              ],
            ),

            const SizedBox(height: 9),

            Row(
              children: [
                _summaryCard(
                  title: 'Done Today',
                  value: doneToday,
                  icon: Icons.task_alt,
                  color: Colors.green,
                  onTap: () {
                    _openTasks(
                      statusFilter: 'Completed Today',
                      clearFilters: true,
                    );
                  },
                ),

                const SizedBox(width: 9),

                _summaryCard(
                  title: 'Pinned',
                  value: pinned,
                  icon: Icons.push_pin,
                  color: Colors.amber,
                  onTap: () {
                    _openTasks(pinnedOnly: true, clearFilters: true);
                  },
                ),
              ],
            ),

            const SizedBox(height: 25),

            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Categories',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                  ),
                ),

                TextButton.icon(
                  onPressed: _openCategoryManager,
                  icon: const Icon(Icons.settings_outlined, size: 17),
                  label: const Text('Manage'),
                ),
              ],
            ),

            const SizedBox(height: 9),

            SizedBox(
              height: 145,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: availableCategories.length,
                separatorBuilder: (context, index) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  return _categoryCard(availableCategories[index]);
                },
              ),
            ),

            const SizedBox(height: 25),

            const Text(
              'Quick Actions',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 10),

            GridView.count(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.25,
              children: [
                _quickAction(
                  title: 'Focus',
                  icon: Icons.center_focus_strong_outlined,
                  color: Colors.redAccent,
                  onTap: _openFocusMode,
                ),

                _quickAction(
                  title: 'Search',
                  icon: Icons.search,
                  color: Colors.deepPurple,
                  onTap: _openGlobalSearch,
                ),

                _quickAction(
                  title: 'Add Task',
                  icon: Icons.add_task,
                  color: Colors.blue,
                  onTap: _addTask,
                ),

                _quickAction(
                  title: 'Checklists',
                  icon: Icons.checklist_outlined,
                  color: Colors.green,
                  onTap: _openChecklists,
                ),

                _quickAction(
                  title: 'Templates',
                  icon: Icons.description_outlined,
                  color: Colors.indigo,
                  onTap: _openTemplates,
                ),

                _quickAction(
                  title: 'Backup',
                  icon: Icons.cloud_sync_outlined,
                  color: Colors.cyan,
                  onTap: _openBackup,
                ),

                _quickAction(
                  title: 'Calendar',
                  icon: Icons.calendar_month_outlined,
                  color: Colors.purple,
                  onTap: () async {
                    await Navigator.pushNamed(context, '/calendar');

                    await _refreshDashboard();
                  },
                ),

                _quickAction(
                  title: 'Categories',
                  icon: Icons.category_outlined,
                  color: Colors.teal,
                  onTap: _openCategoryManager,
                ),

                _quickAction(
                  title: 'History',
                  icon: Icons.history,
                  color: Colors.blueGrey,
                  onTap: () async {
                    await Navigator.pushNamed(context, '/history');

                    await _refreshDashboard();
                  },
                ),

                _quickAction(
                  title: 'Statistics',
                  icon: Icons.bar_chart_outlined,
                  color: Colors.orange,
                  onTap: () async {
                    await Navigator.pushNamed(context, '/statistics');

                    await _refreshDashboard();
                  },
                ),

                _quickAction(
                  title: 'Settings',
                  icon: Icons.settings_outlined,
                  color: Colors.grey,
                  onTap: () async {
                    await Navigator.pushNamed(context, '/settings');

                    await _refreshDashboard();
                  },
                ),
              ],
            ),

            const SizedBox(height: 25),

            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Important Tasks',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                  ),
                ),

                TextButton(
                  onPressed: () {
                    _openTasks(clearFilters: true);
                  },
                  child: const Text('View All'),
                ),
              ],
            ),

            const SizedBox(height: 8),

            if (important.isEmpty)
              const Padding(
                padding: EdgeInsets.all(35),
                child: Center(
                  child: Text(
                    'Nothing urgent right now.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              )
            else
              ...important.map(_taskCard),
          ],
        ),
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addTask,
        icon: const Icon(Icons.add),
        label: const Text('Add Task'),
      ),

      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 0,
        onTap: (index) {
          if (index == 1) {
            Navigator.pushReplacementNamed(context, '/tasks');
          }

          if (index == 2) {
            Navigator.pushReplacementNamed(context, '/profile');
          }
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Home',
          ),

          BottomNavigationBarItem(
            icon: Icon(Icons.check_box_outlined),
            activeIcon: Icon(Icons.check_box),
            label: 'Tasks',
          ),

          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();

    super.dispose();
  }
}
