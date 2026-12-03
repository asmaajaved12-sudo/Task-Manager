import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/task_model.dart';
import '../services/focus_session_storage.dart';

class CustomReviewScreen extends StatefulWidget {
  const CustomReviewScreen({super.key});

  @override
  State<CustomReviewScreen> createState() => _CustomReviewScreenState();
}

class _CustomReviewScreenState extends State<CustomReviewScreen> {
  bool loading = true;

  List<FocusSession> focusSessions = [];

  late DateTime startDate;
  late DateTime endDate;

  static const int maxRangeDays = 366;

  static const List<String> monthNames = [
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

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    final DateTime today = _dateOnly(DateTime.now());

    startDate = today.subtract(const Duration(days: 29));

    endDate = today;

    _load();
  }

  // ============================================================
  // LOAD
  // ============================================================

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

  DateTime get endExclusive {
    return _dateOnly(endDate).add(const Duration(days: 1));
  }

  bool _insideRange(DateTime value) {
    return !value.isBefore(startDate) && value.isBefore(endExclusive);
  }

  int get rangeDays {
    return endDate.difference(startDate).inDays + 1;
  }

  String _dateText(DateTime date) {
    return '${date.day} '
        '${monthNames[date.month - 1]} '
        '${date.year}';
  }

  String get rangeText {
    if (_sameDay(startDate, endDate)) {
      return _dateText(startDate);
    }

    return '${_dateText(startDate)} - ${_dateText(endDate)}';
  }

  // ============================================================
  // RANGE PICKER
  // ============================================================

  Future<void> _chooseRange() async {
    final DateTime now = _dateOnly(DateTime.now());

    final DateTimeRange? result = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020, 1, 1),
      lastDate: now,
      initialDateRange: DateTimeRange(start: startDate, end: endDate),
      helpText: 'SELECT REVIEW RANGE',
      saveText: 'APPLY',
    );

    if (result == null) {
      return;
    }

    final DateTime newStart = _dateOnly(result.start);

    final DateTime newEnd = _dateOnly(result.end);

    final int days = newEnd.difference(newStart).inDays + 1;

    if (days > maxRangeDays) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).hideCurrentSnackBar();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Custom Review supports a maximum range of 366 days.'),
        ),
      );

      return;
    }

    setState(() {
      startDate = newStart;

      endDate = newEnd;
    });
  }

  // ============================================================
  // QUICK RANGE
  // ============================================================

  void _setQuickRange(int days) {
    final DateTime today = _dateOnly(DateTime.now());

    setState(() {
      endDate = today;

      startDate = today.subtract(Duration(days: days - 1));
    });
  }

  void _setThisMonth() {
    final DateTime now = DateTime.now();

    setState(() {
      startDate = DateTime(now.year, now.month, 1);

      endDate = _dateOnly(now);
    });
  }

  void _setThisYear() {
    final DateTime now = DateTime.now();

    setState(() {
      startDate = DateTime(now.year, 1, 1);

      endDate = _dateOnly(now);
    });
  }

  // ============================================================
  // COMPLETED TASKS
  // ============================================================

  List<TaskModel> get completedTasks {
    return taskList.where((task) {
      if (!task.completed) {
        return false;
      }

      final DateTime? completedAt = task.completedAt;

      if (completedAt == null) {
        return false;
      }

      return _insideRange(completedAt);
    }).toList();
  }

  int get completedTaskCount => completedTasks.length;

  // ============================================================
  // FOCUS
  // ============================================================

  List<FocusSession> get selectedFocusSessions {
    return focusSessions.where((session) {
      return _insideRange(session.completedAt);
    }).toList();
  }

  int get focusSessionCount => selectedFocusSessions.length;

  int get totalFocusMinutes {
    return selectedFocusSessions.fold<int>(0, (total, session) {
      return total + session.durationMinutes;
    });
  }

  // ============================================================
  // ACTIVE DAYS
  // ============================================================

  int get activeDays {
    final Set<DateTime> days = {};

    for (final TaskModel task in completedTasks) {
      final DateTime? completedAt = task.completedAt;

      if (completedAt != null) {
        days.add(_dateOnly(completedAt));
      }
    }

    for (final FocusSession session in selectedFocusSessions) {
      days.add(_dateOnly(session.completedAt));
    }

    return days.length;
  }

  double get activeDayRate {
    if (rangeDays <= 0) {
      return 0;
    }

    return activeDays / rangeDays;
  }

  // ============================================================
  // AVERAGES
  // ============================================================

  double get averageFocusPerDay {
    if (rangeDays <= 0) {
      return 0;
    }

    return totalFocusMinutes / rangeDays;
  }

  double get averageFocusPerActiveDay {
    if (activeDays <= 0) {
      return 0;
    }

    return totalFocusMinutes / activeDays;
  }

  double get averageTasksPerActiveDay {
    if (activeDays <= 0) {
      return 0;
    }

    return completedTaskCount / activeDays;
  }

  // ============================================================
  // TOP CATEGORY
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

    DateTime? best;
    int highest = -1;

    for (final MapEntry<DateTime, int> entry in counts.entries) {
      if (entry.value > highest) {
        highest = entry.value;

        best = entry.key;
      }
    }

    if (best == null) {
      return 'â€”';
    }

    return '${_dateText(best)} â€¢ $highest tasks';
  }

  // ============================================================
  // BEST FOCUS DAY
  // ============================================================

  String get bestFocusDay {
    if (selectedFocusSessions.isEmpty) {
      return 'â€”';
    }

    final Map<DateTime, int> minutes = {};

    for (final FocusSession session in selectedFocusSessions) {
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

    return '${_dateText(best)} â€¢ $highest min';
  }

  // ============================================================
  // DAILY BREAKDOWN
  // ============================================================

  List<_CustomReviewDay> get dailyBreakdown {
    final List<_CustomReviewDay> result = [];

    for (int index = 0; index < rangeDays; index++) {
      final DateTime day = startDate.add(Duration(days: index));

      int completed = 0;
      int focusMinutes = 0;
      int focusCount = 0;

      for (final TaskModel task in completedTasks) {
        final DateTime? completedAt = task.completedAt;

        if (completedAt != null && _sameDay(completedAt, day)) {
          completed++;
        }
      }

      for (final FocusSession session in selectedFocusSessions) {
        if (_sameDay(session.completedAt, day)) {
          focusMinutes += session.durationMinutes;

          focusCount++;
        }
      }

      result.add(
        _CustomReviewDay(
          date: day,
          completedTasks: completed,
          focusSessions: focusCount,
          focusMinutes: focusMinutes,
        ),
      );
    }

    return result;
  }

  List<_CustomReviewDay> get activeDailyBreakdown {
    return dailyBreakdown.where((day) {
      return day.completedTasks > 0 || day.focusMinutes > 0;
    }).toList();
  }

  // ============================================================
  // COPY
  // ============================================================

  Future<void> _copyReview() async {
    final StringBuffer buffer = StringBuffer();

    buffer.writeln('CUSTOM PRODUCTIVITY REVIEW');

    buffer.writeln('Range: $rangeText');

    buffer.writeln('Days: $rangeDays');

    buffer.writeln();

    buffer.writeln('Completed Tasks: $completedTaskCount');

    buffer.writeln('Focus Sessions: $focusSessionCount');

    buffer.writeln('Focus Minutes: $totalFocusMinutes');

    buffer.writeln('Active Days: $activeDays / $rangeDays');

    buffer.writeln();

    buffer.writeln('Top Category: $topCategory');

    buffer.writeln('Best Task Day: $bestTaskDay');

    buffer.writeln('Best Focus Day: $bestFocusDay');

    buffer.writeln(
      'Average Focus Per Day: ${averageFocusPerDay.toStringAsFixed(1)} min',
    );

    buffer.writeln(
      'Average Focus Per Active Day: ${averageFocusPerActiveDay.toStringAsFixed(1)} min',
    );

    buffer.writeln(
      'Average Tasks Per Active Day: ${averageTasksPerActiveDay.toStringAsFixed(1)}',
    );

    buffer.writeln();

    buffer.writeln('ACTIVE DAY BREAKDOWN');

    if (activeDailyBreakdown.isEmpty) {
      buffer.writeln('No activity recorded in this range.');
    } else {
      for (final _CustomReviewDay day in activeDailyBreakdown) {
        buffer.writeln(
          '${_dateText(day.date)}: '
          '${day.completedTasks} completed tasks, '
          '${day.focusSessions} focus sessions, '
          '${day.focusMinutes} focus minutes',
        );
      }
    }

    await Clipboard.setData(ClipboardData(text: buffer.toString()));

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Custom review copied to clipboard.')),
    );
  }

  // ============================================================
  // STAT CARD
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
        crossAxisAlignment: CrossAxisAlignment.start,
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
  // QUICK CHIP
  // ============================================================

  Widget _quickChip({required String text, required VoidCallback onPressed}) {
    return ActionChip(label: Text(text), onPressed: onPressed);
  }

  // ============================================================
  // DAY CARD
  // ============================================================

  Widget _dayCard(_CustomReviewDay day) {
    final bool hasActivity = day.completedTasks > 0 || day.focusMinutes > 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: hasActivity
            ? Theme.of(context).colorScheme.surfaceContainerHighest
            : Theme.of(
                context,
              ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 82,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${day.date.day} '
                  '${monthNames[day.date.month - 1]}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),

                Text(
                  '${day.date.year}',
                  style: const TextStyle(color: Colors.grey, fontSize: 9),
                ),
              ],
            ),
          ),

          Expanded(
            child: Row(
              children: [
                const Icon(Icons.check_circle_outline, size: 16),

                const SizedBox(width: 4),

                Text(
                  '${day.completedTasks}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),

          Expanded(
            child: Row(
              children: [
                const Icon(Icons.center_focus_strong_outlined, size: 16),

                const SizedBox(width: 4),

                Text(
                  '${day.focusSessions}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),

          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const Icon(Icons.timer_outlined, size: 16),

                const SizedBox(width: 4),

                Text(
                  '${day.focusMinutes}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),

                const Text(
                  'm',
                  style: TextStyle(color: Colors.grey, fontSize: 9),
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
    final List<_CustomReviewDay> activeDaysList = activeDailyBreakdown;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Custom Review',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),

        actions: [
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
                  // RANGE
                  // ========================================
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.primaryContainer.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.date_range_outlined, size: 31),

                            const SizedBox(width: 10),

                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Selected Range',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey,
                                    ),
                                  ),

                                  const SizedBox(height: 2),

                                  Text(
                                    rangeText,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),

                                  const SizedBox(height: 2),

                                  Text(
                                    '$rangeDays days',
                                    style: const TextStyle(
                                      color: Colors.grey,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 13),

                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: FilledButton.icon(
                            onPressed: _chooseRange,
                            icon: const Icon(Icons.calendar_month_outlined),
                            label: const Text('Choose Date Range'),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 11),

                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _quickChip(
                          text: '7 Days',
                          onPressed: () {
                            _setQuickRange(7);
                          },
                        ),

                        const SizedBox(width: 7),

                        _quickChip(
                          text: '30 Days',
                          onPressed: () {
                            _setQuickRange(30);
                          },
                        ),

                        const SizedBox(width: 7),

                        _quickChip(
                          text: '90 Days',
                          onPressed: () {
                            _setQuickRange(90);
                          },
                        ),

                        const SizedBox(width: 7),

                        _quickChip(
                          text: 'This Month',
                          onPressed: _setThisMonth,
                        ),

                        const SizedBox(width: 7),

                        _quickChip(text: 'This Year', onPressed: _setThisYear),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // ========================================
                  // SUMMARY
                  // ========================================
                  Row(
                    children: [
                      _statCard(
                        title: 'Completed',
                        value: '$completedTaskCount',
                        icon: Icons.check_circle_outline,
                      ),

                      const SizedBox(width: 8),

                      _statCard(
                        title: 'Focus Sessions',
                        value: '$focusSessionCount',
                        icon: Icons.center_focus_strong_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  Row(
                    children: [
                      _statCard(
                        title: 'Focus Minutes',
                        value: '$totalFocusMinutes',
                        icon: Icons.timer_outlined,
                      ),

                      const SizedBox(width: 8),

                      _statCard(
                        title: 'Active Days',
                        value: '$activeDays/$rangeDays',
                        icon: Icons.event_available_outlined,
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Active Day Rate',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),

                            Text(
                              '${(activeDayRate * 100).round()}%',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 8),

                        LinearProgressIndicator(
                          value: activeDayRate.clamp(0, 1),
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // ========================================
                  // INSIGHTS
                  // ========================================
                  const Text(
                    'Range Insights',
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
                          icon: Icons.task_alt_outlined,
                          title: 'Best Task Day',
                          value: bestTaskDay,
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.timer_outlined,
                          title: 'Best Focus Day',
                          value: bestFocusDay,
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.analytics_outlined,
                          title: 'Average Focus / Day',
                          value: '${averageFocusPerDay.toStringAsFixed(1)} min',
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.event_available_outlined,
                          title: 'Focus / Active Day',
                          value:
                              '${averageFocusPerActiveDay.toStringAsFixed(1)} min',
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.checklist_outlined,
                          title: 'Tasks / Active Day',
                          value: averageTasksPerActiveDay.toStringAsFixed(1),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // ========================================
                  // BREAKDOWN
                  // ========================================
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Active Day Breakdown',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      Text(
                        '${activeDaysList.length}',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),

                  const SizedBox(height: 4),

                  const Text(
                    'Only days with task completion or Focus activity are shown.',
                    style: TextStyle(color: Colors.grey, fontSize: 10),
                  ),

                  const SizedBox(height: 9),

                  if (activeDaysList.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 45),
                      child: Column(
                        children: [
                          Icon(
                            Icons.event_busy_outlined,
                            size: 60,
                            color: Colors.grey,
                          ),

                          SizedBox(height: 10),

                          Text(
                            'No Activity In This Range',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...activeDaysList.map(_dayCard),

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
                            'Completed-task statistics depend on completedAt. Older completed tasks without a completion timestamp cannot be placed inside a custom historical range.',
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
// DAY MODEL
// ============================================================

class _CustomReviewDay {
  final DateTime date;

  final int completedTasks;
  final int focusSessions;
  final int focusMinutes;

  const _CustomReviewDay({
    required this.date,
    required this.completedTasks,
    required this.focusSessions,
    required this.focusMinutes,
  });
}
