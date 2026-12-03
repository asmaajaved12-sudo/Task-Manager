import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../services/focus_session_storage.dart';
import '../services/focus_timer_settings.dart';

import 'weekly_review_screen.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  bool loading = true;

  Timer? refreshTimer;

  List<FocusSession> focusSessions = [];

  FocusTimerSettings focusSettings = FocusTimerSettingsStorage.defaults;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    _load();

    refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) {
        return;
      }

      _load(silent: true);
    });
  }

  // ============================================================
  // LOAD
  // ============================================================

  Future<void> _load({bool silent = false}) async {
    final List<FocusSession> sessions = await FocusSessionStorage.getSessions();

    final FocusTimerSettings settings = await FocusTimerSettingsStorage.load();

    if (!mounted) {
      return;
    }

    setState(() {
      focusSessions = sessions;
      focusSettings = settings;

      if (!silent) {
        loading = false;
      }
    });
  }

  // ============================================================
  // WEEKLY REVIEW
  // ============================================================

  Future<void> _openWeeklyReview() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const WeeklyReviewScreen()),
    );

    await _load();
  }

  // ============================================================
  // DATE HELPERS
  // ============================================================

  DateTime _dateOnly(DateTime value) {
    return DateTime(value.year, value.month, value.day);
  }

  bool _sameDay(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  bool _isToday(DateTime value) {
    return _sameDay(value, DateTime.now());
  }

  // ============================================================
  // TASK TIME
  // ============================================================

  TimeOfDay _parseTime(String value) {
    try {
      final String text = value.trim();

      if (text.isEmpty) {
        return const TimeOfDay(hour: 23, minute: 59);
      }

      final String upper = text.toUpperCase();

      if (upper.contains('AM') || upper.contains('PM')) {
        final List<String> parts = text.split(' ');

        if (parts.length < 2) {
          throw const FormatException();
        }

        final List<String> timeParts = parts.first.split(':');

        int hour = int.parse(timeParts[0]);

        final int minute = timeParts.length > 1 ? int.parse(timeParts[1]) : 0;

        final String period = parts.last.toUpperCase();

        if (period == 'PM' && hour != 12) {
          hour += 12;
        }

        if (period == 'AM' && hour == 12) {
          hour = 0;
        }

        return TimeOfDay(hour: hour, minute: minute);
      }

      final List<String> parts = text.split(':');

      if (parts.length >= 2) {
        return TimeOfDay(
          hour: int.parse(parts[0]),
          minute: int.parse(parts[1]),
        );
      }
    } catch (_) {}

    return const TimeOfDay(hour: 23, minute: 59);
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

  // ============================================================
  // TASK STATS
  // ============================================================

  int get totalTasks => taskList.length;

  int get completedTasks => taskList.where((task) => task.completed).length;

  int get pendingTasks => taskList.where((task) => !task.completed).length;

  int get pinnedTasks =>
      taskList.where((task) => task.pinned && !task.completed).length;

  int get overdueTasks {
    final DateTime now = DateTime.now();

    return taskList.where((task) {
      return !task.completed && _dueDateTime(task).isBefore(now);
    }).length;
  }

  int get todayTaskCount {
    final DateTime now = DateTime.now();

    return taskList.where((task) {
      return _sameDay(task.date, now);
    }).length;
  }

  int get todayCompletedTasks {
    final DateTime now = DateTime.now();

    return taskList.where((task) {
      if (!task.completed) {
        return false;
      }

      final DateTime? completedAt = task.completedAt;

      if (completedAt != null) {
        return _sameDay(completedAt, now);
      }

      return _sameDay(task.date, now);
    }).length;
  }

  int get todayPendingTasks {
    final DateTime now = DateTime.now();

    return taskList.where((task) {
      return !task.completed && _sameDay(task.date, now);
    }).length;
  }

  double get overallCompletion {
    if (totalTasks == 0) {
      return 0;
    }

    return completedTasks / totalTasks;
  }

  // ============================================================
  // FOCUS STATS
  // ============================================================

  int get totalFocusMinutes {
    return focusSessions.fold<int>(0, (total, session) {
      return total + session.durationMinutes;
    });
  }

  int get todayFocusSessions {
    return focusSessions.where((session) {
      return _isToday(session.completedAt);
    }).length;
  }

  int get todayFocusMinutes {
    return focusSessions
        .where((session) {
          return _isToday(session.completedAt);
        })
        .fold<int>(0, (total, session) {
          return total + session.durationMinutes;
        });
  }

  int get thisWeekFocusMinutes {
    final DateTime now = DateTime.now();

    final DateTime today = _dateOnly(now);

    final DateTime monday = today.subtract(Duration(days: now.weekday - 1));

    final DateTime nextMonday = monday.add(const Duration(days: 7));

    return focusSessions
        .where((session) {
          final DateTime date = _dateOnly(session.completedAt);

          return !date.isBefore(monday) && date.isBefore(nextMonday);
        })
        .fold<int>(0, (total, session) {
          return total + session.durationMinutes;
        });
  }

  // ============================================================
  // STREAKS
  // ============================================================

  int get completionStreak {
    final Set<DateTime> days = {};

    for (final TaskModel task in taskList) {
      final DateTime? completedAt = task.completedAt;

      if (task.completed && completedAt != null) {
        days.add(_dateOnly(completedAt));
      }
    }

    if (days.isEmpty) {
      return 0;
    }

    DateTime cursor = _dateOnly(DateTime.now());

    if (!days.contains(cursor)) {
      final DateTime yesterday = cursor.subtract(const Duration(days: 1));

      if (!days.contains(yesterday)) {
        return 0;
      }

      cursor = yesterday;
    }

    int count = 0;

    while (days.contains(cursor)) {
      count++;

      cursor = cursor.subtract(const Duration(days: 1));
    }

    return count;
  }

  int get focusStreak {
    final Set<DateTime> days = focusSessions
        .map((session) => _dateOnly(session.completedAt))
        .toSet();

    if (days.isEmpty) {
      return 0;
    }

    DateTime cursor = _dateOnly(DateTime.now());

    if (!days.contains(cursor)) {
      final DateTime yesterday = cursor.subtract(const Duration(days: 1));

      if (!days.contains(yesterday)) {
        return 0;
      }

      cursor = yesterday;
    }

    int count = 0;

    while (days.contains(cursor)) {
      count++;

      cursor = cursor.subtract(const Duration(days: 1));
    }

    return count;
  }

  // ============================================================
  // PRODUCTIVITY SCORE
  // ============================================================

  int get todayProductivityScore {
    double taskScore = 0;

    final int todayTasks = todayTaskCount;

    if (todayTasks > 0) {
      taskScore = todayCompletedTasks / todayTasks;
    } else if (todayCompletedTasks > 0) {
      taskScore = 1;
    }

    final int dailyGoal = math.max(1, focusSettings.dailyGoal);

    final double focusScore = math.min(1, todayFocusSessions / dailyGoal);

    final double score = (taskScore * 60) + (focusScore * 40);

    return score.round().clamp(0, 100);
  }

  String get scoreLabel {
    final int score = todayProductivityScore;

    if (score >= 90) {
      return 'Excellent';
    }

    if (score >= 70) {
      return 'Strong';
    }

    if (score >= 50) {
      return 'Good Start';
    }

    if (score > 0) {
      return 'In Progress';
    }

    return 'Start Today';
  }

  // ============================================================
  // 7 DAYS
  // ============================================================

  List<_ProductivityDay> _lastSevenDays() {
    final DateTime today = _dateOnly(DateTime.now());

    final List<_ProductivityDay> result = [];

    for (int offset = 6; offset >= 0; offset--) {
      final DateTime day = today.subtract(Duration(days: offset));

      int completed = 0;
      int focusMinutes = 0;

      for (final TaskModel task in taskList) {
        final DateTime? completedAt = task.completedAt;

        if (task.completed &&
            completedAt != null &&
            _sameDay(completedAt, day)) {
          completed++;
        }
      }

      for (final FocusSession session in focusSessions) {
        if (_sameDay(session.completedAt, day)) {
          focusMinutes += session.durationMinutes;
        }
      }

      result.add(
        _ProductivityDay(
          date: day,
          completedTasks: completed,
          focusMinutes: focusMinutes,
        ),
      );
    }

    return result;
  }

  String _weekday(DateTime date) {
    switch (date.weekday) {
      case DateTime.monday:
        return 'Mon';

      case DateTime.tuesday:
        return 'Tue';

      case DateTime.wednesday:
        return 'Wed';

      case DateTime.thursday:
        return 'Thu';

      case DateTime.friday:
        return 'Fri';

      case DateTime.saturday:
        return 'Sat';

      default:
        return 'Sun';
    }
  }

  // ============================================================
  // CATEGORY
  // ============================================================

  List<_CategoryStatistic> _categoryStatistics() {
    final Map<String, _CategoryStatistic> data = {};

    for (final TaskModel task in taskList) {
      final String category = task.category.trim().isEmpty
          ? 'Uncategorized'
          : task.category.trim();

      final _CategoryStatistic? old = data[category];

      if (old == null) {
        data[category] = _CategoryStatistic(
          name: category,
          total: 1,
          completed: task.completed ? 1 : 0,
        );
      } else {
        data[category] = _CategoryStatistic(
          name: category,
          total: old.total + 1,
          completed: old.completed + (task.completed ? 1 : 0),
        );
      }
    }

    final List<_CategoryStatistic> result = data.values.toList();

    result.sort((first, second) {
      return second.total.compareTo(first.total);
    });

    return result;
  }

  // ============================================================
  // PRIORITY
  // ============================================================

  int _priorityCount(String priority) {
    return taskList.where((task) {
      return task.priority.toLowerCase() == priority.toLowerCase();
    }).length;
  }

  int _priorityPending(String priority) {
    return taskList.where((task) {
      return !task.completed &&
          task.priority.toLowerCase() == priority.toLowerCase();
    }).length;
  }

  // ============================================================
  // STAT CARD
  // ============================================================

  Widget _statCard({
    required String title,
    required String value,
    required IconData icon,
    String? subtitle,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(icon, size: 22),

            const SizedBox(height: 7),

            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 2),

            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey, fontSize: 10),
            ),

            if (subtitle != null) ...[
              const SizedBox(height: 2),

              Text(
                subtitle,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.grey, fontSize: 8),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ============================================================
  // SCORE
  // ============================================================

  Widget _scoreCard() {
    final int score = todayProductivityScore;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).colorScheme.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 90,
            height: 90,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 90,
                  height: 90,
                  child: CircularProgressIndicator(
                    value: score / 100,
                    strokeWidth: 9,
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.surface.withValues(alpha: 0.35),
                  ),
                ),

                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$score',
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const Text(
                      '/ 100',
                      style: TextStyle(color: Colors.grey, fontSize: 9),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(width: 15),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Today Productivity',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 3),

                Text(
                  scoreLabel,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 9),

                Text(
                  '$todayCompletedTasks tasks completed â€¢ '
                  '$todayFocusMinutes focus minutes',
                  style: const TextStyle(color: Colors.grey, fontSize: 11),
                ),

                const SizedBox(height: 4),

                const Text(
                  'Score uses today task completion (60%) and daily Focus goal progress (40%).',
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: 9,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // WEEK CHART
  // ============================================================

  Widget _weeklyChart() {
    final List<_ProductivityDay> data = _lastSevenDays();

    final int highestTaskCount = data.fold<int>(0, (current, item) {
      return math.max(current, item.completedTasks);
    });

    final int highestFocus = data.fold<int>(0, (current, item) {
      return math.max(current, item.focusMinutes);
    });

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 13),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.insights_outlined),

              SizedBox(width: 8),

              Expanded(
                child: Text(
                  '7-Day Productivity',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),

          const SizedBox(height: 4),

          const Text(
            'Tall bar = completed tasks. Small line = Focus minutes.',
            style: TextStyle(color: Colors.grey, fontSize: 9),
          ),

          const SizedBox(height: 18),

          SizedBox(
            height: 175,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: data.map((item) {
                final double taskRatio = highestTaskCount == 0
                    ? 0
                    : item.completedTasks / highestTaskCount;

                final double focusRatio = highestFocus == 0
                    ? 0
                    : item.focusMinutes / highestFocus;

                final double taskHeight = item.completedTasks == 0
                    ? 5
                    : math.max(12, taskRatio * 88).toDouble();

                final double focusWidth = item.focusMinutes == 0
                    ? 3
                    : math.max(5, focusRatio * 24).toDouble();

                return Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        item.completedTasks == 0
                            ? ''
                            : '${item.completedTasks}',
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 3),

                      Tooltip(
                        message:
                            '${item.completedTasks} completed tasks\n'
                            '${item.focusMinutes} focus minutes',
                        child: Container(
                          width: 20,
                          height: taskHeight,
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 5),

                      Container(
                        width: focusWidth,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.orange,
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),

                      const SizedBox(height: 7),

                      Text(
                        _weekday(item.date),
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 10,
                        ),
                      ),

                      Text(
                        '${item.date.day}',
                        style: const TextStyle(color: Colors.grey, fontSize: 8),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // CATEGORY
  // ============================================================

  Widget _categorySection() {
    final List<_CategoryStatistic> data = _categoryStatistics();

    if (data.isEmpty) {
      return const SizedBox();
    }

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.category_outlined),

              SizedBox(width: 8),

              Text(
                'Category Progress',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ],
          ),

          const SizedBox(height: 14),

          ...data.map((item) {
            final double progress = item.total == 0
                ? 0
                : item.completed / item.total;

            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),

                      Text(
                        '${item.completed} / ${item.total}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 5),

                  LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    borderRadius: BorderRadius.circular(20),
                  ),

                  const SizedBox(height: 3),

                  Text(
                    '${(progress * 100).round()}% complete',
                    style: const TextStyle(color: Colors.grey, fontSize: 9),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // ============================================================
  // PRIORITY
  // ============================================================

  Widget _prioritySection() {
    const List<String> priorities = ['High', 'Medium', 'Low'];

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.flag_outlined),

              SizedBox(width: 8),

              Text(
                'Priority Overview',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ],
          ),

          const SizedBox(height: 13),

          ...priorities.map((priority) {
            final int total = _priorityCount(priority);

            final int pending = _priorityPending(priority);

            final int done = total - pending;

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  Icon(
                    Icons.circle,
                    size: 10,
                    color: priority == 'High'
                        ? Colors.red
                        : priority == 'Medium'
                        ? Colors.orange
                        : Colors.green,
                  ),

                  const SizedBox(width: 9),

                  Expanded(
                    child: Text(
                      priority,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),

                  Text(
                    '$done done',
                    style: const TextStyle(fontSize: 10, color: Colors.grey),
                  ),

                  const SizedBox(width: 11),

                  Text(
                    '$pending pending',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final bool hasCategories = _categoryStatistics().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Productivity Dashboard',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),

        actions: [
          IconButton(
            tooltip: 'Weekly Review',
            onPressed: _openWeeklyReview,
            icon: const Icon(Icons.summarize_outlined),
          ),

          IconButton(
            tooltip: 'Refresh',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                children: [
                  _scoreCard(),

                  const SizedBox(height: 11),

                  SizedBox(
                    height: 52,
                    child: FilledButton.tonalIcon(
                      onPressed: _openWeeklyReview,
                      icon: const Icon(Icons.summarize_outlined),
                      label: const Text('Open Weekly Review'),
                    ),
                  ),

                  const SizedBox(height: 24),

                  const Text(
                    'Tasks',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 9),

                  Row(
                    children: [
                      _statCard(
                        title: 'Completed',
                        value: '$completedTasks',
                        icon: Icons.check_circle_outline,
                      ),

                      const SizedBox(width: 8),

                      _statCard(
                        title: 'Pending',
                        value: '$pendingTasks',
                        icon: Icons.pending_actions_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  Row(
                    children: [
                      _statCard(
                        title: 'Overdue',
                        value: '$overdueTasks',
                        icon: Icons.warning_amber_outlined,
                      ),

                      const SizedBox(width: 8),

                      _statCard(
                        title: 'Pinned',
                        value: '$pinnedTasks',
                        icon: Icons.push_pin_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Overall Completion',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),

                            Text(
                              '${(overallCompletion * 100).round()}%',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 9),

                        LinearProgressIndicator(
                          value: overallCompletion,
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(20),
                        ),

                        const SizedBox(height: 7),

                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '$completedTasks of $totalTasks tasks completed',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  const Text(
                    'Focus',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 9),

                  Row(
                    children: [
                      _statCard(
                        title: 'Today',
                        value: '$todayFocusMinutes min',
                        icon: Icons.center_focus_strong_outlined,
                        subtitle: '$todayFocusSessions sessions',
                      ),

                      const SizedBox(width: 8),

                      _statCard(
                        title: 'This Week',
                        value: '$thisWeekFocusMinutes min',
                        icon: Icons.date_range_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  Row(
                    children: [
                      _statCard(
                        title: 'Total Focus',
                        value: '$totalFocusMinutes min',
                        icon: Icons.timer_outlined,
                      ),

                      const SizedBox(width: 8),

                      _statCard(
                        title: 'Focus Streak',
                        value: '$focusStreak days',
                        icon: Icons.local_fire_department_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  Row(
                    children: [
                      _statCard(
                        title: 'Task Streak',
                        value: '$completionStreak days',
                        icon: Icons.military_tech_outlined,
                      ),

                      const SizedBox(width: 8),

                      _statCard(
                        title: 'Today Pending',
                        value: '$todayPendingTasks',
                        icon: Icons.today_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  _weeklyChart(),

                  if (hasCategories) ...[
                    const SizedBox(height: 14),

                    _categorySection(),
                  ],

                  const SizedBox(height: 14),

                  _prioritySection(),

                  const SizedBox(height: 15),

                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, size: 18, color: Colors.blue),

                        SizedBox(width: 8),

                        Expanded(
                          child: Text(
                            'Older completed tasks without completedAt can contribute to overall totals, but they may not appear in weekly completion charts or streak calculations because their exact completion date is unknown.',
                            style: TextStyle(fontSize: 10, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  @override
  void dispose() {
    refreshTimer?.cancel();

    super.dispose();
  }
}

// ============================================================
// PRODUCTIVITY DAY
// ============================================================

class _ProductivityDay {
  final DateTime date;
  final int completedTasks;
  final int focusMinutes;

  const _ProductivityDay({
    required this.date,
    required this.completedTasks,
    required this.focusMinutes,
  });
}

// ============================================================
// CATEGORY STATISTIC
// ============================================================

class _CategoryStatistic {
  final String name;
  final int total;
  final int completed;

  const _CategoryStatistic({
    required this.name,
    required this.total,
    required this.completed,
  });
}
