import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/task_model.dart';
import '../services/focus_session_storage.dart';

import 'custom_review_screen.dart';

class YearlyReviewScreen extends StatefulWidget {
  const YearlyReviewScreen({super.key});

  @override
  State<YearlyReviewScreen> createState() => _YearlyReviewScreenState();
}

class _YearlyReviewScreenState extends State<YearlyReviewScreen> {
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
  // CUSTOM REVIEW
  // ============================================================

  Future<void> _openCustomReview() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CustomReviewScreen()),
    );

    await _load();
  }

  // ============================================================
  // YEAR
  // ============================================================

  int get currentYear => DateTime.now().year;

  int get previousYear => currentYear - 1;

  // ============================================================
  // COMPLETED TASKS
  // ============================================================

  List<TaskModel> _completedInYear(int year) {
    return taskList.where((task) {
      if (!task.completed) {
        return false;
      }

      final DateTime? completedAt = task.completedAt;

      if (completedAt == null) {
        return false;
      }

      return completedAt.year == year;
    }).toList();
  }

  List<TaskModel> get currentCompleted => _completedInYear(currentYear);

  List<TaskModel> get previousCompleted => _completedInYear(previousYear);

  int get currentCompletedCount => currentCompleted.length;

  int get previousCompletedCount => previousCompleted.length;

  // ============================================================
  // FOCUS
  // ============================================================

  List<FocusSession> _focusInYear(int year) {
    return focusSessions.where((session) {
      return session.completedAt.year == year;
    }).toList();
  }

  List<FocusSession> get currentFocus => _focusInYear(currentYear);

  List<FocusSession> get previousFocus => _focusInYear(previousYear);

  int _focusMinutes(List<FocusSession> sessions) {
    return sessions.fold<int>(0, (total, session) {
      return total + session.durationMinutes;
    });
  }

  int get currentFocusMinutes => _focusMinutes(currentFocus);

  int get previousFocusMinutes => _focusMinutes(previousFocus);

  // ============================================================
  // ACTIVE MONTHS
  // ============================================================

  int _activeMonths(int year) {
    final Set<int> months = {};

    for (final TaskModel task in _completedInYear(year)) {
      final DateTime? completedAt = task.completedAt;

      if (completedAt != null) {
        months.add(completedAt.month);
      }
    }

    for (final FocusSession session in _focusInYear(year)) {
      months.add(session.completedAt.month);
    }

    return months.length;
  }

  int get currentActiveMonths => _activeMonths(currentYear);

  int get previousActiveMonths => _activeMonths(previousYear);

  // ============================================================
  // ACTIVE DAYS
  // ============================================================

  DateTime _dateOnly(DateTime value) {
    return DateTime(value.year, value.month, value.day);
  }

  int _activeDays(int year) {
    final Set<DateTime> days = {};

    for (final TaskModel task in _completedInYear(year)) {
      final DateTime? completedAt = task.completedAt;

      if (completedAt != null) {
        days.add(_dateOnly(completedAt));
      }
    }

    for (final FocusSession session in _focusInYear(year)) {
      days.add(_dateOnly(session.completedAt));
    }

    return days.length;
  }

  int get currentActiveDays => _activeDays(currentYear);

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
  // MONTH BREAKDOWN
  // ============================================================

  List<_YearMonthData> get monthBreakdown {
    final List<_YearMonthData> result = [];

    for (int month = 1; month <= 12; month++) {
      int completedTasks = 0;
      int focusMinutes = 0;
      int focusSessionCount = 0;

      for (final TaskModel task in taskList) {
        if (!task.completed) {
          continue;
        }

        final DateTime? completedAt = task.completedAt;

        if (completedAt == null) {
          continue;
        }

        if (completedAt.year == currentYear && completedAt.month == month) {
          completedTasks++;
        }
      }

      for (final FocusSession session in focusSessions) {
        if (session.completedAt.year == currentYear &&
            session.completedAt.month == month) {
          focusMinutes += session.durationMinutes;

          focusSessionCount++;
        }
      }

      result.add(
        _YearMonthData(
          month: month,
          completedTasks: completedTasks,
          focusSessions: focusSessionCount,
          focusMinutes: focusMinutes,
        ),
      );
    }

    return result;
  }

  // ============================================================
  // BEST MONTH
  // ============================================================

  String get bestMonth {
    _YearMonthData? best;

    int highestScore = -1;

    for (final _YearMonthData month in monthBreakdown) {
      final int score = (month.completedTasks * 25) + month.focusMinutes;

      if (score > highestScore) {
        highestScore = score;

        best = month;
      }
    }

    if (best == null || (best.completedTasks == 0 && best.focusMinutes == 0)) {
      return 'â€”';
    }

    return monthNames[best.month - 1];
  }

  String get bestFocusMonth {
    _YearMonthData? best;

    int highest = -1;

    for (final _YearMonthData month in monthBreakdown) {
      if (month.focusMinutes > highest) {
        highest = month.focusMinutes;

        best = month;
      }
    }

    if (best == null || highest <= 0) {
      return 'â€”';
    }

    return '${monthNames[best.month - 1]} â€¢ $highest min';
  }

  String get bestTaskMonth {
    _YearMonthData? best;

    int highest = -1;

    for (final _YearMonthData month in monthBreakdown) {
      if (month.completedTasks > highest) {
        highest = month.completedTasks;

        best = month;
      }
    }

    if (best == null || highest <= 0) {
      return 'â€”';
    }

    return '${monthNames[best.month - 1]} â€¢ $highest tasks';
  }

  // ============================================================
  // AVERAGES
  // ============================================================

  int get elapsedMonths {
    final DateTime now = DateTime.now();

    if (now.year == currentYear) {
      return now.month;
    }

    return 12;
  }

  double get averageTasksPerMonth {
    if (elapsedMonths <= 0) {
      return 0;
    }

    return currentCompletedCount / elapsedMonths;
  }

  double get averageFocusPerMonth {
    if (elapsedMonths <= 0) {
      return 0;
    }

    return currentFocusMinutes / elapsedMonths;
  }

  double get averageFocusPerActiveDay {
    if (currentActiveDays <= 0) {
      return 0;
    }

    return currentFocusMinutes / currentActiveDays;
  }

  // ============================================================
  // DELTA
  // ============================================================

  String _delta(int current, int previous, {String suffix = ''}) {
    final int difference = current - previous;

    if (difference == 0) {
      return 'Same as previous year';
    }

    if (difference > 0) {
      return '+$difference$suffix vs previous year';
    }

    return '$difference$suffix vs previous year';
  }

  // ============================================================
  // COPY
  // ============================================================

  Future<void> _copyReview() async {
    final StringBuffer buffer = StringBuffer();

    buffer.writeln('YEARLY PRODUCTIVITY REVIEW');

    buffer.writeln('Year: $currentYear');

    buffer.writeln();

    buffer.writeln('Completed Tasks: $currentCompletedCount');

    buffer.writeln('Previous Year: $previousCompletedCount');

    buffer.writeln();

    buffer.writeln('Focus Sessions: ${currentFocus.length}');

    buffer.writeln('Focus Minutes: $currentFocusMinutes');

    buffer.writeln('Previous Year Focus Minutes: $previousFocusMinutes');

    buffer.writeln();

    buffer.writeln('Active Months: $currentActiveMonths');

    buffer.writeln('Active Days: $currentActiveDays');

    buffer.writeln('Top Category: $topCategory');

    buffer.writeln('Best Overall Month: $bestMonth');

    buffer.writeln('Best Task Month: $bestTaskMonth');

    buffer.writeln('Best Focus Month: $bestFocusMonth');

    buffer.writeln(
      'Average Tasks Per Month: ${averageTasksPerMonth.toStringAsFixed(1)}',
    );

    buffer.writeln(
      'Average Focus Per Month: ${averageFocusPerMonth.toStringAsFixed(1)} min',
    );

    buffer.writeln();

    buffer.writeln('MONTHLY BREAKDOWN');

    for (final _YearMonthData month in monthBreakdown) {
      buffer.writeln(
        '${monthNames[month.month - 1]}: '
        '${month.completedTasks} completed tasks, '
        '${month.focusSessions} focus sessions, '
        '${month.focusMinutes} focus minutes',
      );
    }

    await Clipboard.setData(ClipboardData(text: buffer.toString()));

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Yearly review copied to clipboard.')),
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
  // MONTH CARD
  // ============================================================

  Widget _monthCard(_YearMonthData month) {
    final bool currentMonth =
        DateTime.now().year == currentYear &&
        DateTime.now().month == month.month;

    final bool best = bestMonth == monthNames[month.month - 1];

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: currentMonth || best
            ? Theme.of(
                context,
              ).colorScheme.primaryContainer.withValues(alpha: 0.40)
            : Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          CircleAvatar(
            child: Text(
              monthNames[month.month - 1].substring(0, 1),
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
                    Flexible(
                      child: Text(
                        monthNames[month.month - 1],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),

                    if (best) ...[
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
                  '${month.focusSessions} focus sessions',
                  style: const TextStyle(color: Colors.grey, fontSize: 9),
                ),
              ],
            ),
          ),

          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${month.completedTasks} tasks',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 2),

              Text(
                '${month.focusMinutes} min focus',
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
          'Yearly Review',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),

        actions: [
          IconButton(
            tooltip: 'Custom Review',
            onPressed: loading ? null : _openCustomReview,
            icon: const Icon(Icons.date_range_outlined),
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
                  // ========================================
                  // HEADER
                  // ========================================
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
                        const Icon(Icons.calendar_today_outlined, size: 38),

                        const SizedBox(width: 12),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$currentYear Review',
                                style: const TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),

                              const SizedBox(height: 3),

                              Text(
                                '$elapsedMonths of 12 months',
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),

                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '$currentActiveMonths',
                              style: const TextStyle(
                                fontSize: 27,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            const Text(
                              'active months',
                              style: TextStyle(color: Colors.grey, fontSize: 9),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 11),

                  // ========================================
                  // CUSTOM REVIEW BUTTON
                  // ========================================
                  SizedBox(
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: _openCustomReview,
                      icon: const Icon(Icons.date_range_outlined),
                      label: const Text('Custom Date Range Review'),
                    ),
                  ),

                  const SizedBox(height: 15),

                  // ========================================
                  // COMPARISON
                  // ========================================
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
                        title: 'Active Months',
                        value: '$currentActiveMonths',
                        comparison: _delta(
                          currentActiveMonths,
                          previousActiveMonths,
                        ),
                        icon: Icons.calendar_month_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // ========================================
                  // INSIGHTS
                  // ========================================
                  const Text(
                    'Year Insights',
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
                          icon: Icons.emoji_events_outlined,
                          title: 'Best Overall Month',
                          value: bestMonth,
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.task_alt_outlined,
                          title: 'Best Task Month',
                          value: bestTaskMonth,
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.timer_outlined,
                          title: 'Best Focus Month',
                          value: bestFocusMonth,
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.event_available_outlined,
                          title: 'Active Days',
                          value: '$currentActiveDays',
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.analytics_outlined,
                          title: 'Avg Tasks / Month',
                          value: averageTasksPerMonth.toStringAsFixed(1),
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.hourglass_bottom_outlined,
                          title: 'Avg Focus / Month',
                          value:
                              '${averageFocusPerMonth.toStringAsFixed(1)} min',
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.date_range_outlined,
                          title: 'Focus / Active Day',
                          value:
                              '${averageFocusPerActiveDay.toStringAsFixed(1)} min',
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // ========================================
                  // MONTHS
                  // ========================================
                  const Text(
                    'January - December',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 9),

                  ...monthBreakdown.map(_monthCard),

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
                            'Yearly task statistics use completedAt. Older completed tasks without an exact completion date remain in overall task totals but cannot be assigned to a specific month or year.',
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
// YEAR MONTH DATA
// ============================================================

class _YearMonthData {
  final int month;

  final int completedTasks;
  final int focusSessions;
  final int focusMinutes;

  const _YearMonthData({
    required this.month,
    required this.completedTasks,
    required this.focusSessions,
    required this.focusMinutes,
  });
}
