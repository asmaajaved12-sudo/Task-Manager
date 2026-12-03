import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/task_model.dart';
import '../services/focus_session_storage.dart';

import 'yearly_review_screen.dart';

class MonthlyReviewScreen extends StatefulWidget {
  const MonthlyReviewScreen({super.key});

  @override
  State<MonthlyReviewScreen> createState() => _MonthlyReviewScreenState();
}

class _MonthlyReviewScreenState extends State<MonthlyReviewScreen> {
  bool loading = true;

  List<FocusSession> focusSessions = [];

  static const List<String> monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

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
  // YEARLY REVIEW
  // ============================================================

  Future<void> _openYearlyReview() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const YearlyReviewScreen()),
    );

    await _load();
  }

  // ============================================================
  // DATE HELPERS
  // ============================================================

  DateTime _dateOnly(DateTime value) {
    return DateTime(value.year, value.month, value.day);
  }

  DateTime get currentMonthStart {
    final DateTime now = DateTime.now();

    return DateTime(now.year, now.month, 1);
  }

  DateTime get nextMonthStart {
    return DateTime(currentMonthStart.year, currentMonthStart.month + 1, 1);
  }

  DateTime get previousMonthStart {
    return DateTime(currentMonthStart.year, currentMonthStart.month - 1, 1);
  }

  DateTime get previousMonthEnd => currentMonthStart;

  bool _insideRange(DateTime value, DateTime start, DateTime end) {
    return !value.isBefore(start) && value.isBefore(end);
  }

  int _daysInMonth(DateTime month) {
    return DateTime(month.year, month.month + 1, 0).day;
  }

  // ============================================================
  // COMPLETED TASKS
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

  List<TaskModel> get currentCompleted =>
      _completedBetween(currentMonthStart, nextMonthStart);

  List<TaskModel> get previousCompleted =>
      _completedBetween(previousMonthStart, previousMonthEnd);

  int get currentCompletedCount => currentCompleted.length;

  int get previousCompletedCount => previousCompleted.length;

  // ============================================================
  // FOCUS
  // ============================================================

  List<FocusSession> _focusBetween(DateTime start, DateTime end) {
    return focusSessions.where((session) {
      return _insideRange(session.completedAt, start, end);
    }).toList();
  }

  List<FocusSession> get currentFocus =>
      _focusBetween(currentMonthStart, nextMonthStart);

  List<FocusSession> get previousFocus =>
      _focusBetween(previousMonthStart, previousMonthEnd);

  int _focusMinutes(List<FocusSession> sessions) {
    return sessions.fold<int>(0, (total, session) {
      return total + session.durationMinutes;
    });
  }

  int get currentFocusMinutes => _focusMinutes(currentFocus);

  int get previousFocusMinutes => _focusMinutes(previousFocus);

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

  int get currentActiveDays => _activeDays(currentMonthStart, nextMonthStart);

  int get previousActiveDays =>
      _activeDays(previousMonthStart, previousMonthEnd);

  // ============================================================
  // DAILY AVERAGES
  // ============================================================

  int get elapsedDaysThisMonth {
    final DateTime now = DateTime.now();

    if (now.year == currentMonthStart.year &&
        now.month == currentMonthStart.month) {
      return now.day;
    }

    return _daysInMonth(currentMonthStart);
  }

  double get averageFocusMinutesPerDay {
    if (elapsedDaysThisMonth <= 0) {
      return 0;
    }

    return currentFocusMinutes / elapsedDaysThisMonth;
  }

  double get averageCompletedPerActiveDay {
    if (currentActiveDays == 0) {
      return 0;
    }

    return currentCompletedCount / currentActiveDays;
  }

  // ============================================================
  // TOP CATEGORY
  // ============================================================

  String get topCategory {
    if (currentCompleted.isEmpty) {
      return 'â€”';
    }

    final Map<String, int> counts = {};

    for (final TaskModel task in currentCompleted) {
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
  // BEST FOCUS DAY
  // ============================================================

  String get bestFocusDay {
    if (currentFocus.isEmpty) {
      return 'â€”';
    }

    final Map<DateTime, int> minutes = {};

    for (final FocusSession session in currentFocus) {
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

    return '${best.day} ${monthNames[best.month - 1]} â€¢ $highest min';
  }

  // ============================================================
  // BEST TASK DAY
  // ============================================================

  String get bestTaskDay {
    if (currentCompleted.isEmpty) {
      return 'â€”';
    }

    final Map<DateTime, int> count = {};

    for (final TaskModel task in currentCompleted) {
      final DateTime? completedAt = task.completedAt;

      if (completedAt == null) {
        continue;
      }

      final DateTime day = _dateOnly(completedAt);

      count[day] = (count[day] ?? 0) + 1;
    }

    DateTime? best;
    int highest = -1;

    for (final MapEntry<DateTime, int> entry in count.entries) {
      if (entry.value > highest) {
        highest = entry.value;
        best = entry.key;
      }
    }

    if (best == null) {
      return 'â€”';
    }

    return '${best.day} ${monthNames[best.month - 1]} â€¢ $highest tasks';
  }

  // ============================================================
  // WEEK BREAKDOWN
  // ============================================================

  List<_MonthWeek> get weekBreakdown {
    final List<_MonthWeek> result = [];

    final int totalDays = _daysInMonth(currentMonthStart);

    int startDay = 1;
    int weekNumber = 1;

    while (startDay <= totalDays) {
      final int endDay = (startDay + 6) > totalDays ? totalDays : startDay + 6;

      final DateTime start = DateTime(
        currentMonthStart.year,
        currentMonthStart.month,
        startDay,
      );

      final DateTime endExclusive = DateTime(
        currentMonthStart.year,
        currentMonthStart.month,
        endDay,
      ).add(const Duration(days: 1));

      final int completed = _completedBetween(start, endExclusive).length;

      final List<FocusSession> focus = _focusBetween(start, endExclusive);

      result.add(
        _MonthWeek(
          weekNumber: weekNumber,
          startDay: startDay,
          endDay: endDay,
          completedTasks: completed,
          focusMinutes: _focusMinutes(focus),
          focusSessions: focus.length,
        ),
      );

      startDay += 7;
      weekNumber++;
    }

    return result;
  }

  String get bestWeek {
    final List<_MonthWeek> weeks = weekBreakdown;

    _MonthWeek? best;

    int bestScore = -1;

    for (final _MonthWeek week in weeks) {
      final int score = (week.completedTasks * 25) + week.focusMinutes;

      if (score > bestScore) {
        bestScore = score;
        best = week;
      }
    }

    if (best == null || (best.completedTasks == 0 && best.focusMinutes == 0)) {
      return 'â€”';
    }

    return 'Week ${best.weekNumber}';
  }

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
  // DELTA
  // ============================================================

  String _delta(int current, int previous, {String suffix = ''}) {
    final int difference = current - previous;

    if (difference == 0) {
      return 'Same as previous month';
    }

    if (difference > 0) {
      return '+$difference$suffix vs previous month';
    }

    return '$difference$suffix vs previous month';
  }

  // ============================================================
  // COPY
  // ============================================================

  Future<void> _copyReview() async {
    final StringBuffer buffer = StringBuffer();

    buffer.writeln('MONTHLY PRODUCTIVITY REVIEW');

    buffer.writeln(
      '${monthNames[currentMonthStart.month - 1]} '
      '${currentMonthStart.year}',
    );

    buffer.writeln();

    buffer.writeln('Completed Tasks: $currentCompletedCount');

    buffer.writeln('Previous Month Completed Tasks: $previousCompletedCount');

    buffer.writeln();

    buffer.writeln('Focus Sessions: ${currentFocus.length}');

    buffer.writeln('Focus Minutes: $currentFocusMinutes');

    buffer.writeln('Previous Month Focus Minutes: $previousFocusMinutes');

    buffer.writeln();

    buffer.writeln('Active Days: $currentActiveDays');

    buffer.writeln('Top Category: $topCategory');

    buffer.writeln('Best Focus Day: $bestFocusDay');

    buffer.writeln('Best Task Day: $bestTaskDay');

    buffer.writeln('Best Week: $bestWeek');

    buffer.writeln(
      'Average Focus Per Day: ${averageFocusMinutesPerDay.toStringAsFixed(1)} min',
    );

    buffer.writeln('Overdue Carryover: $overdueCarryover');

    buffer.writeln();

    buffer.writeln('WEEK BREAKDOWN');

    for (final _MonthWeek week in weekBreakdown) {
      buffer.writeln(
        'Week ${week.weekNumber} '
        '(${week.startDay}-${week.endDay}): '
        '${week.completedTasks} completed tasks, '
        '${week.focusSessions} focus sessions, '
        '${week.focusMinutes} focus minutes',
      );
    }

    await Clipboard.setData(ClipboardData(text: buffer.toString()));

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Monthly review copied to clipboard.')),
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
              style: const TextStyle(color: Colors.grey, fontSize: 10),
            ),

            const SizedBox(height: 4),

            Text(
              comparison,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.grey, fontSize: 8),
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
  // WEEK CARD
  // ============================================================

  Widget _weekCard(_MonthWeek week) {
    final bool isBest = bestWeek == 'Week ${week.weekNumber}';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: isBest
            ? Theme.of(
                context,
              ).colorScheme.primaryContainer.withValues(alpha: 0.45)
            : Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          CircleAvatar(
            child: Text(
              '${week.weekNumber}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),

          const SizedBox(width: 11),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Week ${week.weekNumber}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),

                    if (isBest) ...[
                      const SizedBox(width: 6),

                      const Icon(
                        Icons.emoji_events_outlined,
                        size: 16,
                        color: Colors.amber,
                      ),
                    ],
                  ],
                ),

                const SizedBox(height: 3),

                Text(
                  '${week.startDay}-${week.endDay} '
                  '${monthNames[currentMonthStart.month - 1]}',
                  style: const TextStyle(color: Colors.grey, fontSize: 10),
                ),
              ],
            ),
          ),

          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${week.completedTasks} tasks',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                ),
              ),

              const SizedBox(height: 2),

              Text(
                '${week.focusMinutes} min focus',
                style: const TextStyle(color: Colors.grey, fontSize: 9),
              ),
            ],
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
          'Monthly Review',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),

        actions: [
          IconButton(
            tooltip: 'Yearly Review',
            onPressed: loading ? null : _openYearlyReview,
            icon: const Icon(Icons.calendar_today_outlined),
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
                        const Icon(
                          Icons.calendar_view_month_outlined,
                          size: 38,
                        ),

                        const SizedBox(width: 12),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                monthNames[currentMonthStart.month - 1],
                                style: const TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),

                              const SizedBox(height: 3),

                              Text(
                                '${currentMonthStart.year} â€¢ '
                                'Day $elapsedDaysThisMonth of '
                                '${_daysInMonth(currentMonthStart)}',
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),

                        Text(
                          '$currentActiveDays',
                          style: const TextStyle(
                            fontSize: 27,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(width: 4),

                        const Text(
                          'days',
                          style: TextStyle(color: Colors.grey, fontSize: 10),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 11),

                  // ============================================
                  // YEARLY BUTTON
                  // ============================================
                  SizedBox(
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: _openYearlyReview,
                      icon: const Icon(Icons.calendar_today_outlined),
                      label: const Text('Open Yearly Review'),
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
                        value: '$currentCompletedCount',
                        comparison: _delta(
                          currentCompletedCount,
                          previousCompletedCount,
                        ),
                        icon: Icons.check_circle_outline,
                      ),

                      const SizedBox(width: 8),

                      _comparisonCard(
                        title: 'Focus Sessions',
                        value: '${currentFocus.length}',
                        comparison: _delta(
                          currentFocus.length,
                          previousFocus.length,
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
                        value: '$currentFocusMinutes',
                        comparison: _delta(
                          currentFocusMinutes,
                          previousFocusMinutes,
                          suffix: ' min',
                        ),
                        icon: Icons.timer_outlined,
                      ),

                      const SizedBox(width: 8),

                      _comparisonCard(
                        title: 'Active Days',
                        value: '$currentActiveDays',
                        comparison: _delta(
                          currentActiveDays,
                          previousActiveDays,
                        ),
                        icon: Icons.event_available_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // ============================================
                  // INSIGHTS
                  // ============================================
                  const Text(
                    'Month Insights',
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
                          value: topCategory,
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.timer_outlined,
                          title: 'Best Focus Day',
                          value: bestFocusDay,
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.task_alt_outlined,
                          title: 'Best Task Day',
                          value: bestTaskDay,
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.emoji_events_outlined,
                          title: 'Best Week',
                          value: bestWeek,
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.analytics_outlined,
                          title: 'Average Daily Focus',
                          value:
                              '${averageFocusMinutesPerDay.toStringAsFixed(1)} min',
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.checklist_outlined,
                          title: 'Tasks per Active Day',
                          value: averageCompletedPerActiveDay.toStringAsFixed(
                            1,
                          ),
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.warning_amber_outlined,
                          title: 'Current Overdue Carryover',
                          value: '$overdueCarryover',
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // ============================================
                  // WEEK BREAKDOWN
                  // ============================================
                  const Text(
                    'Week Breakdown',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 9),

                  ...weekBreakdown.map(_weekCard),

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
                            'Monthly task comparisons use completedAt. Older completed tasks without an exact completion timestamp are excluded from monthly completion comparisons.',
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
// MONTH WEEK
// ============================================================

class _MonthWeek {
  final int weekNumber;
  final int startDay;
  final int endDay;

  final int completedTasks;
  final int focusMinutes;
  final int focusSessions;

  const _MonthWeek({
    required this.weekNumber,
    required this.startDay,
    required this.endDay,
    required this.completedTasks,
    required this.focusMinutes,
    required this.focusSessions,
  });
}
