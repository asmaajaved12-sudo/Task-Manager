import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../services/focus_session_storage.dart';

class ProductivityPersonalBestsScreen extends StatefulWidget {
  const ProductivityPersonalBestsScreen({super.key});

  @override
  State<ProductivityPersonalBestsScreen> createState() =>
      _ProductivityPersonalBestsScreenState();
}

class _ProductivityPersonalBestsScreenState
    extends State<ProductivityPersonalBestsScreen> {
  bool loading = true;

  List<FocusSession> focusSessions = [];

  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const List<String> _weekdays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<FocusSession> loaded = await FocusSessionStorage.getSessions();

    if (!mounted) {
      return;
    }

    setState(() {
      focusSessions = loaded;
      loading = false;
    });
  }

  DateTime _dateOnly(DateTime value) {
    return DateTime(value.year, value.month, value.day);
  }

  DateTime _weekStart(DateTime value) {
    final DateTime date = _dateOnly(value);

    return date.subtract(Duration(days: date.weekday - 1));
  }

  String _dateText(DateTime date) {
    return '${date.day} '
        '${_months[date.month - 1]} '
        '${date.year}';
  }

  String _weekText(DateTime start) {
    final DateTime end = start.add(const Duration(days: 6));

    return '${_dateText(start)} - ${_dateText(end)}';
  }

  List<TaskModel> get completedTasks {
    return taskList.where((task) {
      return task.completed && task.completedAt != null;
    }).toList();
  }

  int get totalCompletedTasks => completedTasks.length;

  int get totalFocusSessions => focusSessions.length;

  int get totalFocusMinutes {
    return focusSessions.fold<int>(0, (total, session) {
      return total + session.durationMinutes;
    });
  }

  String get totalFocusTimeText {
    final int hours = totalFocusMinutes ~/ 60;

    final int minutes = totalFocusMinutes % 60;

    if (hours <= 0) {
      return '$minutes min';
    }

    if (minutes == 0) {
      return '${hours}h';
    }

    return '${hours}h ${minutes}m';
  }

  // ============================================================
  // ACTIVE DAYS
  // ============================================================

  Set<DateTime> get focusActiveDays {
    return focusSessions
        .map((session) => _dateOnly(session.completedAt))
        .toSet();
  }

  Set<DateTime> get productivityActiveDays {
    final Set<DateTime> result = {...focusActiveDays};

    for (final TaskModel task in completedTasks) {
      final DateTime? completedAt = task.completedAt;

      if (completedAt != null) {
        result.add(_dateOnly(completedAt));
      }
    }

    return result;
  }

  int _longestStreak(Set<DateTime> source) {
    if (source.isEmpty) {
      return 0;
    }

    final List<DateTime> days = source.toList()..sort();

    int longest = 1;
    int current = 1;

    for (int index = 1; index < days.length; index++) {
      final int difference = days[index].difference(days[index - 1]).inDays;

      if (difference == 1) {
        current++;

        if (current > longest) {
          longest = current;
        }
      } else if (difference > 1) {
        current = 1;
      }
    }

    return longest;
  }

  int get longestFocusStreak => _longestStreak(focusActiveDays);

  int get longestProductivityStreak => _longestStreak(productivityActiveDays);

  // ============================================================
  // BEST FOCUS DAY
  // ============================================================

  String get bestFocusDay {
    if (focusSessions.isEmpty) {
      return 'â€”';
    }

    final Map<DateTime, int> minutes = {};

    for (final FocusSession session in focusSessions) {
      final DateTime day = _dateOnly(session.completedAt);

      minutes[day] = (minutes[day] ?? 0) + session.durationMinutes;
    }

    DateTime? bestDay;
    int bestMinutes = 0;

    for (final MapEntry<DateTime, int> entry in minutes.entries) {
      if (entry.value > bestMinutes) {
        bestMinutes = entry.value;
        bestDay = entry.key;
      }
    }

    if (bestDay == null) {
      return 'â€”';
    }

    return '${_dateText(bestDay)} â€¢ '
        '$bestMinutes min';
  }

  // ============================================================
  // BEST TASK DAY
  // ============================================================

  String get bestTaskDay {
    if (completedTasks.isEmpty) {
      return 'â€”';
    }

    final Map<DateTime, int> counts = {};

    for (final TaskModel task in completedTasks) {
      final DateTime? completedAt = task.completedAt;

      if (completedAt == null) {
        continue;
      }

      final DateTime day = _dateOnly(completedAt);

      counts[day] = (counts[day] ?? 0) + 1;
    }

    DateTime? bestDay;
    int bestCount = 0;

    for (final MapEntry<DateTime, int> entry in counts.entries) {
      if (entry.value > bestCount) {
        bestCount = entry.value;
        bestDay = entry.key;
      }
    }

    if (bestDay == null) {
      return 'â€”';
    }

    return '${_dateText(bestDay)} â€¢ '
        '$bestCount tasks';
  }

  // ============================================================
  // BEST PRODUCTIVITY DAY
  // ============================================================

  String get bestProductivityDay {
    final Map<DateTime, int> taskCounts = {};
    final Map<DateTime, int> focusMinutes = {};

    for (final TaskModel task in completedTasks) {
      final DateTime? completedAt = task.completedAt;

      if (completedAt == null) {
        continue;
      }

      final DateTime day = _dateOnly(completedAt);

      taskCounts[day] = (taskCounts[day] ?? 0) + 1;
    }

    for (final FocusSession session in focusSessions) {
      final DateTime day = _dateOnly(session.completedAt);

      focusMinutes[day] = (focusMinutes[day] ?? 0) + session.durationMinutes;
    }

    final Set<DateTime> days = {...taskCounts.keys, ...focusMinutes.keys};

    if (days.isEmpty) {
      return 'â€”';
    }

    DateTime? best;
    int bestScore = -1;

    for (final DateTime day in days) {
      final int tasks = taskCounts[day] ?? 0;

      final int minutes = focusMinutes[day] ?? 0;

      final int score = (tasks * 25) + minutes;

      if (score > bestScore) {
        bestScore = score;
        best = day;
      }
    }

    if (best == null) {
      return 'â€”';
    }

    return '${_dateText(best)} â€¢ '
        '${taskCounts[best] ?? 0} tasks â€¢ '
        '${focusMinutes[best] ?? 0} min';
  }

  // ============================================================
  // BEST WEEK
  // ============================================================

  String get bestWeek {
    final Map<DateTime, int> taskCounts = {};
    final Map<DateTime, int> focusMinutes = {};

    for (final TaskModel task in completedTasks) {
      final DateTime? completedAt = task.completedAt;

      if (completedAt == null) {
        continue;
      }

      final DateTime week = _weekStart(completedAt);

      taskCounts[week] = (taskCounts[week] ?? 0) + 1;
    }

    for (final FocusSession session in focusSessions) {
      final DateTime week = _weekStart(session.completedAt);

      focusMinutes[week] = (focusMinutes[week] ?? 0) + session.durationMinutes;
    }

    final Set<DateTime> weeks = {...taskCounts.keys, ...focusMinutes.keys};

    if (weeks.isEmpty) {
      return 'â€”';
    }

    DateTime? best;
    int bestScore = -1;

    for (final DateTime week in weeks) {
      final int tasks = taskCounts[week] ?? 0;

      final int minutes = focusMinutes[week] ?? 0;

      final int score = (tasks * 25) + minutes;

      if (score > bestScore) {
        bestScore = score;
        best = week;
      }
    }

    if (best == null) {
      return 'â€”';
    }

    return '${_weekText(best)}\n'
        '${taskCounts[best] ?? 0} tasks â€¢ '
        '${focusMinutes[best] ?? 0} min';
  }

  // ============================================================
  // BEST MONTH
  // ============================================================

  String get bestMonth {
    final Map<int, int> taskCounts = {};
    final Map<int, int> focusMinutes = {};

    for (final TaskModel task in completedTasks) {
      final DateTime? completedAt = task.completedAt;

      if (completedAt == null) {
        continue;
      }

      final int key = completedAt.year * 100 + completedAt.month;

      taskCounts[key] = (taskCounts[key] ?? 0) + 1;
    }

    for (final FocusSession session in focusSessions) {
      final int key =
          session.completedAt.year * 100 + session.completedAt.month;

      focusMinutes[key] = (focusMinutes[key] ?? 0) + session.durationMinutes;
    }

    final Set<int> months = {...taskCounts.keys, ...focusMinutes.keys};

    if (months.isEmpty) {
      return 'â€”';
    }

    int? best;
    int bestScore = -1;

    for (final int key in months) {
      final int tasks = taskCounts[key] ?? 0;

      final int minutes = focusMinutes[key] ?? 0;

      final int score = (tasks * 25) + minutes;

      if (score > bestScore) {
        bestScore = score;
        best = key;
      }
    }

    if (best == null) {
      return 'â€”';
    }

    final int year = best ~/ 100;

    final int month = best % 100;

    return '${_months[month - 1]} $year â€¢ '
        '${taskCounts[best] ?? 0} tasks â€¢ '
        '${focusMinutes[best] ?? 0} min';
  }

  // ============================================================
  // MOST PRODUCTIVE CATEGORY
  // ============================================================

  String get topCategory {
    if (completedTasks.isEmpty) {
      return 'â€”';
    }

    final Map<String, int> counts = {};

    for (final TaskModel task in completedTasks) {
      final String category = task.category.trim().isEmpty
          ? 'Uncategorized'
          : task.category.trim();

      counts[category] = (counts[category] ?? 0) + 1;
    }

    String? best;
    int count = 0;

    for (final MapEntry<String, int> entry in counts.entries) {
      if (entry.value > count) {
        count = entry.value;
        best = entry.key;
      }
    }

    if (best == null) {
      return 'â€”';
    }

    return '$best â€¢ $count tasks';
  }

  // ============================================================
  // MOST FOCUSED TASK
  // ============================================================

  String get mostFocusedTask {
    final Map<String, int> minutes = {};

    for (final FocusSession session in focusSessions) {
      final String title = session.taskTitle?.trim() ?? '';

      if (title.isEmpty) {
        continue;
      }

      minutes[title] = (minutes[title] ?? 0) + session.durationMinutes;
    }

    if (minutes.isEmpty) {
      return 'â€”';
    }

    String? best;
    int bestMinutes = 0;

    for (final MapEntry<String, int> entry in minutes.entries) {
      if (entry.value > bestMinutes) {
        bestMinutes = entry.value;
        best = entry.key;
      }
    }

    if (best == null) {
      return 'â€”';
    }

    return '$best â€¢ $bestMinutes min';
  }

  // ============================================================
  // LONGEST SINGLE SESSION
  // ============================================================

  String get longestSession {
    if (focusSessions.isEmpty) {
      return 'â€”';
    }

    FocusSession best = focusSessions.first;

    for (final FocusSession session in focusSessions.skip(1)) {
      if (session.durationMinutes > best.durationMinutes) {
        best = session;
      }
    }

    final String title = best.taskTitle?.trim().isNotEmpty == true
        ? best.taskTitle!
        : 'General Focus';

    return '${best.durationMinutes} min â€¢ $title';
  }

  // ============================================================
  // AVERAGE SESSION
  // ============================================================

  String get averageSession {
    if (focusSessions.isEmpty) {
      return '0 min';
    }

    final double average = totalFocusMinutes / focusSessions.length;

    return '${average.toStringAsFixed(1)} min';
  }

  // ============================================================
  // FIRST ACTIVITY
  // ============================================================

  String get firstRecordedActivity {
    DateTime? earliest;

    for (final FocusSession session in focusSessions) {
      if (earliest == null || session.completedAt.isBefore(earliest)) {
        earliest = session.completedAt;
      }
    }

    for (final TaskModel task in completedTasks) {
      final DateTime? completedAt = task.completedAt;

      if (completedAt == null) {
        continue;
      }

      if (earliest == null || completedAt.isBefore(earliest)) {
        earliest = completedAt;
      }
    }

    if (earliest == null) {
      return 'â€”';
    }

    return _dateText(earliest);
  }

  // ============================================================
  // FAVORITE FOCUS WEEKDAY
  // ============================================================

  String get favoriteFocusWeekday {
    if (focusSessions.isEmpty) {
      return 'â€”';
    }

    final Map<int, int> minutes = {};

    for (final FocusSession session in focusSessions) {
      final int weekday = session.completedAt.weekday;

      minutes[weekday] = (minutes[weekday] ?? 0) + session.durationMinutes;
    }

    int? bestDay;
    int bestMinutes = 0;

    for (final MapEntry<int, int> entry in minutes.entries) {
      if (entry.value > bestMinutes) {
        bestMinutes = entry.value;
        bestDay = entry.key;
      }
    }

    if (bestDay == null) {
      return 'â€”';
    }

    return '${_weekdays[bestDay - 1]} â€¢ '
        '$bestMinutes min';
  }

  // ============================================================
  // UI
  // ============================================================

  Widget _statCard({
    required String title,
    required String value,
    required IconData icon,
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
            Icon(icon),

            const SizedBox(height: 6),

            Text(
              value,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 2),

            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey, fontSize: 9),
            ),
          ],
        ),
      ),
    );
  }

  Widget _record({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19),

          const SizedBox(width: 10),

          Expanded(child: Text(title)),

          const SizedBox(width: 12),

          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Personal Bests',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: loading ? null : _load,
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
                  Container(
                    padding: const EdgeInsets.all(17),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.primaryContainer.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(19),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.emoji_events_outlined, size: 38),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Your Personal Records',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                'Calculated from completed tasks and Focus history.',
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  Row(
                    children: [
                      _statCard(
                        title: 'Completed Tasks',
                        value: '$totalCompletedTasks',
                        icon: Icons.task_alt_outlined,
                      ),
                      const SizedBox(width: 8),
                      _statCard(
                        title: 'Focus Sessions',
                        value: '$totalFocusSessions',
                        icon: Icons.center_focus_strong_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  Row(
                    children: [
                      _statCard(
                        title: 'Total Focus',
                        value: totalFocusTimeText,
                        icon: Icons.timer_outlined,
                      ),
                      const SizedBox(width: 8),
                      _statCard(
                        title: 'Active Days',
                        value: '${productivityActiveDays.length}',
                        icon: Icons.event_available_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  const Text(
                    'Best Records',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 9),

                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Column(
                      children: [
                        _record(
                          icon: Icons.workspace_premium_outlined,
                          title: 'Best Productivity Day',
                          value: bestProductivityDay,
                        ),

                        const Divider(height: 1),

                        _record(
                          icon: Icons.check_circle_outline,
                          title: 'Best Task Day',
                          value: bestTaskDay,
                        ),

                        const Divider(height: 1),

                        _record(
                          icon: Icons.timer_outlined,
                          title: 'Best Focus Day',
                          value: bestFocusDay,
                        ),

                        const Divider(height: 1),

                        _record(
                          icon: Icons.view_week_outlined,
                          title: 'Best Week',
                          value: bestWeek,
                        ),

                        const Divider(height: 1),

                        _record(
                          icon: Icons.calendar_month_outlined,
                          title: 'Best Month',
                          value: bestMonth,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  const Text(
                    'Focus Records',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 9),

                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Column(
                      children: [
                        _record(
                          icon: Icons.local_fire_department_outlined,
                          title: 'Longest Focus Streak',
                          value: '$longestFocusStreak days',
                        ),

                        const Divider(height: 1),

                        _record(
                          icon: Icons.timeline_outlined,
                          title: 'Longest Productivity Streak',
                          value: '$longestProductivityStreak days',
                        ),

                        const Divider(height: 1),

                        _record(
                          icon: Icons.hourglass_bottom_outlined,
                          title: 'Longest Single Session',
                          value: longestSession,
                        ),

                        const Divider(height: 1),

                        _record(
                          icon: Icons.analytics_outlined,
                          title: 'Average Focus Session',
                          value: averageSession,
                        ),

                        const Divider(height: 1),

                        _record(
                          icon: Icons.favorite_outline,
                          title: 'Favorite Focus Day',
                          value: favoriteFocusWeekday,
                        ),

                        const Divider(height: 1),

                        _record(
                          icon: Icons.assignment_ind_outlined,
                          title: 'Most Focused Task',
                          value: mostFocusedTask,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  const Text(
                    'Task Records',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 9),

                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Column(
                      children: [
                        _record(
                          icon: Icons.category_outlined,
                          title: 'Top Completed Category',
                          value: topCategory,
                        ),

                        const Divider(height: 1),

                        _record(
                          icon: Icons.history_outlined,
                          title: 'First Recorded Activity',
                          value: firstRecordedActivity,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, size: 18, color: Colors.blue),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Historical task records require completedAt. Older completed tasks without a completion timestamp cannot be placed on an exact day, week or month.',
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
}
