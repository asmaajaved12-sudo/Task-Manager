import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/task_model.dart';
import '../services/focus_session_storage.dart';

import 'monthly_review_screen.dart';

class WeeklyReviewScreen extends StatefulWidget {
  const WeeklyReviewScreen({super.key});

  @override
  State<WeeklyReviewScreen> createState() => _WeeklyReviewScreenState();
}

class _WeeklyReviewScreenState extends State<WeeklyReviewScreen> {
  bool loading = true;

  List<FocusSession> focusSessions = [];

  // ============================================================
  // INIT
  // ============================================================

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

  // ============================================================
  // MONTHLY REVIEW
  // ============================================================

  Future<void> _openMonthlyReview() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MonthlyReviewScreen()),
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

  DateTime get currentWeekStart {
    final DateTime now = _dateOnly(DateTime.now());

    return now.subtract(Duration(days: now.weekday - 1));
  }

  DateTime get currentWeekEnd {
    return currentWeekStart.add(const Duration(days: 7));
  }

  DateTime get previousWeekStart {
    return currentWeekStart.subtract(const Duration(days: 7));
  }

  DateTime get previousWeekEnd {
    return currentWeekStart;
  }

  bool _insideRange(DateTime value, DateTime start, DateTime end) {
    return !value.isBefore(start) && value.isBefore(end);
  }

  // ============================================================
  // TASK COMPLETION
  // ============================================================

  List<TaskModel> _completedBetween(DateTime start, DateTime end) {
    return taskList.where((task) {
      if (!task.completed) {
        return false;
      }

      final DateTime? completedAt = task.completedAt;

      if (completedAt == null) {
        return false;
      }

      return _insideRange(completedAt, start, end);
    }).toList();
  }

  int get thisWeekCompleted =>
      _completedBetween(currentWeekStart, currentWeekEnd).length;

  int get lastWeekCompleted =>
      _completedBetween(previousWeekStart, previousWeekEnd).length;

  // ============================================================
  // FOCUS
  // ============================================================

  List<FocusSession> _focusBetween(DateTime start, DateTime end) {
    return focusSessions.where((session) {
      return _insideRange(session.completedAt, start, end);
    }).toList();
  }

  List<FocusSession> get thisWeekFocus =>
      _focusBetween(currentWeekStart, currentWeekEnd);

  List<FocusSession> get lastWeekFocus =>
      _focusBetween(previousWeekStart, previousWeekEnd);

  int _focusMinutes(List<FocusSession> sessions) {
    return sessions.fold<int>(0, (total, session) {
      return total + session.durationMinutes;
    });
  }

  int get thisWeekFocusMinutes => _focusMinutes(thisWeekFocus);

  int get lastWeekFocusMinutes => _focusMinutes(lastWeekFocus);

  // ============================================================
  // ACTIVE DAYS
  // ============================================================

  int _activeDays(DateTime start, DateTime end) {
    final Set<DateTime> days = {};

    for (final TaskModel task in _completedBetween(start, end)) {
      final DateTime? completedAt = task.completedAt;

      if (completedAt != null) {
        days.add(_dateOnly(completedAt));
      }
    }

    for (final FocusSession session in _focusBetween(start, end)) {
      days.add(_dateOnly(session.completedAt));
    }

    return days.length;
  }

  int get thisWeekActiveDays => _activeDays(currentWeekStart, currentWeekEnd);

  int get lastWeekActiveDays => _activeDays(previousWeekStart, previousWeekEnd);

  // ============================================================
  // OVERDUE
  // ============================================================

  TimeOfDay _parseTime(String value) {
    try {
      final String text = value.trim();

      if (text.isEmpty) {
        return const TimeOfDay(hour: 23, minute: 59);
      }

      final String upper = text.toUpperCase();

      if (upper.contains('AM') || upper.contains('PM')) {
        final List<String> pieces = text.split(' ');

        final List<String> timePieces = pieces.first.split(':');

        int hour = int.parse(timePieces[0]);

        final int minute = timePieces.length > 1 ? int.parse(timePieces[1]) : 0;

        final String period = pieces.last.toUpperCase();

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

  int get overdueCarryover {
    final DateTime now = DateTime.now();

    return taskList.where((task) {
      return !task.completed && _dueDateTime(task).isBefore(now);
    }).length;
  }

  // ============================================================
  // TOP CATEGORY
  // ============================================================

  String get topCompletedCategory {
    final List<TaskModel> completed = _completedBetween(
      currentWeekStart,
      currentWeekEnd,
    );

    if (completed.isEmpty) {
      return 'â€”';
    }

    final Map<String, int> counts = {};

    for (final TaskModel task in completed) {
      final String category = task.category.trim().isEmpty
          ? 'Uncategorized'
          : task.category.trim();

      counts[category] = (counts[category] ?? 0) + 1;
    }

    String? best;
    int highest = -1;

    for (final MapEntry<String, int> entry in counts.entries) {
      if (entry.value > highest) {
        highest = entry.value;
        best = entry.key;
      }
    }

    return best ?? 'â€”';
  }

  // ============================================================
  // MOST FOCUSED DAY
  // ============================================================

  String get mostFocusedDay {
    if (thisWeekFocus.isEmpty) {
      return 'â€”';
    }

    final Map<DateTime, int> minutes = {};

    for (final FocusSession session in thisWeekFocus) {
      final DateTime day = _dateOnly(session.completedAt);

      minutes[day] = (minutes[day] ?? 0) + session.durationMinutes;
    }

    DateTime? best;
    int highest = -1;

    for (final MapEntry<DateTime, int> entry in minutes.entries) {
      if (entry.value > highest) {
        highest = entry.value;
        best = entry.key;
      }
    }

    if (best == null) {
      return 'â€”';
    }

    return '${_weekday(best)} â€¢ $highest min';
  }

  // ============================================================
  // DAILY BREAKDOWN
  // ============================================================

  List<_ReviewDay> get weekDays {
    final List<_ReviewDay> result = [];

    for (int index = 0; index < 7; index++) {
      final DateTime day = currentWeekStart.add(Duration(days: index));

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
        _ReviewDay(
          date: day,
          completedTasks: completed,
          focusMinutes: focusMinutes,
        ),
      );
    }

    return result;
  }

  // ============================================================
  // FORMAT
  // ============================================================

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

  String _weekRangeText() {
    final DateTime end = currentWeekEnd.subtract(const Duration(days: 1));

    return '${currentWeekStart.day}/${currentWeekStart.month}'
        ' - '
        '${end.day}/${end.month}/${end.year}';
  }

  String _delta(int current, int previous, {String suffix = ''}) {
    final int difference = current - previous;

    if (difference == 0) {
      return 'Same as last week';
    }

    if (difference > 0) {
      return '+$difference$suffix vs last week';
    }

    return '$difference$suffix vs last week';
  }

  // ============================================================
  // COPY
  // ============================================================

  Future<void> _copyReview() async {
    final StringBuffer buffer = StringBuffer();

    buffer.writeln('WEEKLY PRODUCTIVITY REVIEW');

    buffer.writeln('Week: ${_weekRangeText()}');

    buffer.writeln();

    buffer.writeln('Completed Tasks: $thisWeekCompleted');

    buffer.writeln('Previous Week Completed Tasks: $lastWeekCompleted');

    buffer.writeln();

    buffer.writeln('Focus Sessions: ${thisWeekFocus.length}');

    buffer.writeln('Focus Minutes: $thisWeekFocusMinutes');

    buffer.writeln('Previous Week Focus Minutes: $lastWeekFocusMinutes');

    buffer.writeln();

    buffer.writeln('Active Days: $thisWeekActiveDays / 7');

    buffer.writeln('Top Completed Category: $topCompletedCategory');

    buffer.writeln('Most Focused Day: $mostFocusedDay');

    buffer.writeln('Current Overdue Carryover: $overdueCarryover');

    buffer.writeln();

    buffer.writeln('DAILY BREAKDOWN');

    for (final _ReviewDay day in weekDays) {
      buffer.writeln(
        '${_weekday(day.date)} '
        '${day.date.day}/${day.date.month}: '
        '${day.completedTasks} completed tasks, '
        '${day.focusMinutes} focus minutes',
      );
    }

    await Clipboard.setData(ClipboardData(text: buffer.toString()));

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Weekly review copied to clipboard.')),
    );
  }

  // ============================================================
  // COMPARISON CARD
  // ============================================================

  Widget _comparisonCard({
    required String title,
    required String value,
    required String comparison,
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
            Icon(icon, size: 22),

            const SizedBox(height: 7),

            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),

            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10, color: Colors.grey),
            ),

            const SizedBox(height: 4),

            Text(
              comparison,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 8, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // INSIGHT
  // ============================================================

  Widget _insightRow({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Icon(icon, size: 19),

          const SizedBox(width: 10),

          Expanded(child: Text(title)),

          const SizedBox(width: 8),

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

  // ============================================================
  // DAY CARD
  // ============================================================

  Widget _dayCard(_ReviewDay day) {
    final bool today = _sameDay(day.date, DateTime.now());

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: today
            ? Theme.of(
                context,
              ).colorScheme.primaryContainer.withValues(alpha: 0.45)
            : Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _weekday(day.date),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: today ? Theme.of(context).colorScheme.primary : null,
                  ),
                ),

                Text(
                  '${day.date.day}/${day.date.month}',
                  style: const TextStyle(color: Colors.grey, fontSize: 9),
                ),
              ],
            ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Row(
              children: [
                const Icon(Icons.check_circle_outline, size: 17),

                const SizedBox(width: 5),

                Text(
                  '${day.completedTasks}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),

                const Text(
                  ' completed',
                  style: TextStyle(color: Colors.grey, fontSize: 10),
                ),
              ],
            ),
          ),

          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const Icon(Icons.timer_outlined, size: 17),

                const SizedBox(width: 5),

                Text(
                  '${day.focusMinutes}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),

                const Text(
                  ' min',
                  style: TextStyle(color: Colors.grey, fontSize: 10),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Weekly Review',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Monthly Review',
            onPressed: loading ? null : _openMonthlyReview,
            icon: const Icon(Icons.calendar_view_month_outlined),
          ),

          IconButton(
            tooltip: 'Copy Review',
            onPressed: loading ? null : _copyReview,
            icon: const Icon(Icons.copy_outlined),
          ),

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
                  // ============================================
                  // HEADER
                  // ============================================
                  Container(
                    padding: const EdgeInsets.all(17),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.primaryContainer.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(19),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.summarize_outlined, size: 38),

                        const SizedBox(width: 12),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'This Week',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),

                              const SizedBox(height: 3),

                              Text(
                                _weekRangeText(),
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),

                        Text(
                          '$thisWeekActiveDays/7',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 11),

                  // ============================================
                  // MONTHLY BUTTON
                  // ============================================
                  SizedBox(
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: _openMonthlyReview,
                      icon: const Icon(Icons.calendar_view_month_outlined),
                      label: const Text('Open Monthly Review'),
                    ),
                  ),

                  const SizedBox(height: 15),

                  // ============================================
                  // COMPARISON
                  // ============================================
                  Row(
                    children: [
                      _comparisonCard(
                        title: 'Tasks Completed',
                        value: '$thisWeekCompleted',
                        comparison: _delta(
                          thisWeekCompleted,
                          lastWeekCompleted,
                        ),
                        icon: Icons.check_circle_outline,
                      ),

                      const SizedBox(width: 8),

                      _comparisonCard(
                        title: 'Focus Sessions',
                        value: '${thisWeekFocus.length}',
                        comparison: _delta(
                          thisWeekFocus.length,
                          lastWeekFocus.length,
                        ),
                        icon: Icons.center_focus_strong_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  Row(
                    children: [
                      _comparisonCard(
                        title: 'Focus Minutes',
                        value: '$thisWeekFocusMinutes',
                        comparison: _delta(
                          thisWeekFocusMinutes,
                          lastWeekFocusMinutes,
                          suffix: ' min',
                        ),
                        icon: Icons.timer_outlined,
                      ),

                      const SizedBox(width: 8),

                      _comparisonCard(
                        title: 'Active Days',
                        value: '$thisWeekActiveDays',
                        comparison: _delta(
                          thisWeekActiveDays,
                          lastWeekActiveDays,
                        ),
                        icon: Icons.calendar_month_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // ============================================
                  // INSIGHTS
                  // ============================================
                  const Text(
                    'Week Insights',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 9),

                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Column(
                      children: [
                        _insightRow(
                          icon: Icons.category_outlined,
                          title: 'Top Completed Category',
                          value: topCompletedCategory,
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.local_fire_department_outlined,
                          title: 'Most Focused Day',
                          value: mostFocusedDay,
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.warning_amber_outlined,
                          title: 'Current Overdue Carryover',
                          value: '$overdueCarryover',
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.event_available_outlined,
                          title: 'Active Days',
                          value: '$thisWeekActiveDays of 7',
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // ============================================
                  // DAYS
                  // ============================================
                  const Text(
                    'Daily Breakdown',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 9),

                  ...weekDays.map(_dayCard),

                  const SizedBox(height: 13),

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
                            'Weekly completed-task comparisons use completedAt. Older completed tasks without an exact completion date are excluded from week-to-week comparison.',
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

// ============================================================
// REVIEW DAY
// ============================================================

class _ReviewDay {
  final DateTime date;
  final int completedTasks;
  final int focusMinutes;

  const _ReviewDay({
    required this.date,
    required this.completedTasks,
    required this.focusMinutes,
  });
}
