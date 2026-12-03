import 'package:flutter/material.dart';

import '../services/focus_goal_storage.dart';
import '../services/focus_session_storage.dart';
import '../services/focus_timer_settings.dart';

class FocusGoalProgressScreen extends StatefulWidget {
  const FocusGoalProgressScreen({super.key});

  @override
  State<FocusGoalProgressScreen> createState() =>
      _FocusGoalProgressScreenState();
}

class _FocusGoalProgressScreenState extends State<FocusGoalProgressScreen> {
  bool loading = true;

  List<FocusSession> sessions = [];

  FocusTimerSettings timerSettings = FocusTimerSettingsStorage.defaults;

  FocusGoalSettings goalSettings = FocusGoalStorage.defaults;

  static const List<String> _weekdays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static const List<String> _months = [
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

  // ============================================================
  // LOAD
  // ============================================================

  Future<void> _load() async {
    final List<FocusSession> loadedSessions =
        await FocusSessionStorage.getSessions();

    final FocusTimerSettings loadedTimerSettings =
        await FocusTimerSettingsStorage.load();

    final FocusGoalSettings loadedGoalSettings = await FocusGoalStorage.load();

    if (!mounted) {
      return;
    }

    setState(() {
      sessions = loadedSessions;

      timerSettings = loadedTimerSettings;

      goalSettings = loadedGoalSettings;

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

  DateTime get today {
    return _dateOnly(DateTime.now());
  }

  DateTime get weekStart {
    final DateTime now = today;

    return now.subtract(Duration(days: now.weekday - 1));
  }

  DateTime get weekEndExclusive {
    return weekStart.add(const Duration(days: 7));
  }

  DateTime get monthStart {
    final DateTime now = DateTime.now();

    return DateTime(now.year, now.month, 1);
  }

  DateTime get nextMonthStart {
    return DateTime(monthStart.year, monthStart.month + 1, 1);
  }

  bool _insideRange(DateTime value, DateTime start, DateTime endExclusive) {
    return !value.isBefore(start) && value.isBefore(endExclusive);
  }

  // ============================================================
  // TODAY
  // ============================================================

  List<FocusSession> get todaySessions {
    return sessions.where((session) {
      return _sameDay(session.completedAt, today);
    }).toList();
  }

  int get todaySessionCount => todaySessions.length;

  int get todayMinutes {
    return todaySessions.fold<int>(0, (total, session) {
      return total + session.durationMinutes;
    });
  }

  int get dailyGoal => timerSettings.dailyGoal;

  int get dailyRemaining {
    final int value = dailyGoal - todaySessionCount;

    return value > 0 ? value : 0;
  }

  double get dailyProgress {
    if (dailyGoal <= 0) {
      return 0;
    }

    return (todaySessionCount / dailyGoal).clamp(0.0, 1.0).toDouble();
  }

  // ============================================================
  // WEEK
  // ============================================================

  List<FocusSession> get weekSessions {
    return sessions.where((session) {
      return _insideRange(session.completedAt, weekStart, weekEndExclusive);
    }).toList();
  }

  int get weekSessionCount => weekSessions.length;

  int get weekMinutes {
    return weekSessions.fold<int>(0, (total, session) {
      return total + session.durationMinutes;
    });
  }

  int get weeklyGoal => goalSettings.weeklySessionsGoal;

  int get weeklyRemaining {
    final int value = weeklyGoal - weekSessionCount;

    return value > 0 ? value : 0;
  }

  double get weeklyProgress {
    if (weeklyGoal <= 0) {
      return 0;
    }

    return (weekSessionCount / weeklyGoal).clamp(0.0, 1.0).toDouble();
  }

  // ============================================================
  // MONTH
  // ============================================================

  List<FocusSession> get monthSessions {
    return sessions.where((session) {
      return _insideRange(session.completedAt, monthStart, nextMonthStart);
    }).toList();
  }

  int get monthSessionCount => monthSessions.length;

  int get monthMinutes {
    return monthSessions.fold<int>(0, (total, session) {
      return total + session.durationMinutes;
    });
  }

  int get monthlyGoal => goalSettings.monthlyMinutesGoal;

  int get monthlyRemaining {
    final int value = monthlyGoal - monthMinutes;

    return value > 0 ? value : 0;
  }

  double get monthlyProgress {
    if (monthlyGoal <= 0) {
      return 0;
    }

    return (monthMinutes / monthlyGoal).clamp(0.0, 1.0).toDouble();
  }

  // ============================================================
  // WEEK DAY DATA
  // ============================================================

  List<_GoalDayData> get weekDayData {
    final List<_GoalDayData> result = [];

    for (int index = 0; index < 7; index++) {
      final DateTime date = weekStart.add(Duration(days: index));

      int sessionCount = 0;
      int minutes = 0;

      for (final FocusSession session in weekSessions) {
        if (_sameDay(session.completedAt, date)) {
          sessionCount++;

          minutes += session.durationMinutes;
        }
      }

      result.add(
        _GoalDayData(date: date, sessions: sessionCount, minutes: minutes),
      );
    }

    return result;
  }

  // ============================================================
  // BEST WEEK DAY
  // ============================================================

  String get bestWeekDay {
    final List<_GoalDayData> data = weekDayData;

    _GoalDayData? best;

    for (final _GoalDayData day in data) {
      if (best == null || day.minutes > best.minutes) {
        best = day;
      }
    }

    if (best == null || best.minutes == 0) {
      return 'â€”';
    }

    return '${_weekdays[best.date.weekday - 1]} â€¢ ${best.minutes} min';
  }

  // ============================================================
  // CURRENT STREAK
  // ============================================================

  int get focusStreak {
    final Set<DateTime> activeDays = sessions
        .map((session) => _dateOnly(session.completedAt))
        .toSet();

    if (activeDays.isEmpty) {
      return 0;
    }

    DateTime cursor = today;

    if (!activeDays.contains(cursor)) {
      final DateTime yesterday = cursor.subtract(const Duration(days: 1));

      if (!activeDays.contains(yesterday)) {
        return 0;
      }

      cursor = yesterday;
    }

    int streak = 0;

    while (activeDays.contains(cursor)) {
      streak++;

      cursor = cursor.subtract(const Duration(days: 1));
    }

    return streak;
  }

  // ============================================================
  // MONTH PROJECTION
  // ============================================================

  int get daysInCurrentMonth {
    return DateTime(monthStart.year, monthStart.month + 1, 0).day;
  }

  int get elapsedMonthDays {
    return DateTime.now().day;
  }

  double get averageMinutesPerDay {
    if (elapsedMonthDays <= 0) {
      return 0;
    }

    return monthMinutes / elapsedMonthDays;
  }

  int get projectedMonthMinutes {
    return (averageMinutesPerDay * daysInCurrentMonth).round();
  }

  // ============================================================
  // GOAL STATUS
  // ============================================================

  String _goalStatus(double progress) {
    if (progress >= 1) {
      return 'Goal Completed';
    }

    if (progress >= 0.75) {
      return 'Almost There';
    }

    if (progress >= 0.5) {
      return 'Good Progress';
    }

    if (progress > 0) {
      return 'In Progress';
    }

    return 'Not Started';
  }

  // ============================================================
  // GOAL CARD
  // ============================================================

  Widget _goalCard({
    required String title,
    required IconData icon,
    required String value,
    required String target,
    required String remaining,
    required double progress,
  }) {
    final int percentage = (progress * 100).round();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(child: Icon(icon)),

              const SizedBox(width: 10),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 2),

                    Text(
                      _goalStatus(progress),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),

              Text(
                '$percentage%',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          LinearProgressIndicator(
            value: progress,
            minHeight: 9,
            borderRadius: BorderRadius.circular(20),
          ),

          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: _miniValue(title: 'Current', value: value),
              ),

              Expanded(
                child: _miniValue(title: 'Target', value: target),
              ),

              Expanded(
                child: _miniValue(title: 'Remaining', value: remaining),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ============================================================
  // MINI VALUE
  // ============================================================

  Widget _miniValue({required String title, required String value}) {
    return Column(
      children: [
        Text(
          value,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),

        const SizedBox(height: 2),

        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.grey, fontSize: 9),
        ),
      ],
    );
  }

  // ============================================================
  // INSIGHT ROW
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
          Icon(icon, size: 18),

          const SizedBox(width: 9),

          Expanded(child: Text(title)),

          const SizedBox(width: 8),

          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  // ============================================================
  // WEEK DAY CARD
  // ============================================================

  Widget _weekDayCard(_GoalDayData day) {
    final bool isToday = _sameDay(day.date, today);

    final int highestSessions = weekDayData.fold<int>(0, (highest, item) {
      return item.sessions > highest ? item.sessions : highest;
    });

    final double progress = highestSessions <= 0
        ? 0
        : day.sessions / highestSessions;

    return Expanded(
      child: Column(
        children: [
          SizedBox(
            height: 82,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                heightFactor: progress <= 0
                    ? 0.05
                    : progress.clamp(0.08, 1.0).toDouble(),
                child: Container(
                  width: 21,
                  decoration: BoxDecoration(
                    color: isToday
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.secondary,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(6),
                    ),
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 6),

          Text(
            _weekdays[day.date.weekday - 1],
            style: TextStyle(
              fontSize: 9,
              fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
            ),
          ),

          const SizedBox(height: 2),

          Text(
            '${day.sessions}',
            style: const TextStyle(color: Colors.grey, fontSize: 9),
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
          'Focus Goal Progress',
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
                        const Icon(Icons.track_changes_outlined, size: 38),

                        const SizedBox(width: 12),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Your Focus Goals',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),

                              const SizedBox(height: 3),

                              Text(
                                '$focusStreak day Focus streak',
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // ========================================
                  // DAILY
                  // ========================================
                  _goalCard(
                    title: 'Daily Goal',
                    icon: Icons.today_outlined,
                    value: '$todaySessionCount sessions',
                    target: '$dailyGoal sessions',
                    remaining: '$dailyRemaining',
                    progress: dailyProgress,
                  ),

                  const SizedBox(height: 11),

                  // ========================================
                  // WEEKLY
                  // ========================================
                  _goalCard(
                    title: 'Weekly Goal',
                    icon: Icons.date_range_outlined,
                    value: '$weekSessionCount sessions',
                    target: '$weeklyGoal sessions',
                    remaining: '$weeklyRemaining',
                    progress: weeklyProgress,
                  ),

                  const SizedBox(height: 11),

                  // ========================================
                  // MONTHLY
                  // ========================================
                  _goalCard(
                    title: 'Monthly Goal',
                    icon: Icons.calendar_month_outlined,
                    value: '$monthMinutes min',
                    target: '$monthlyGoal min',
                    remaining: '$monthlyRemaining min',
                    progress: monthlyProgress,
                  ),

                  const SizedBox(height: 24),

                  // ========================================
                  // WEEK BREAKDOWN
                  // ========================================
                  const Text(
                    'This Week',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 9),

                  Container(
                    padding: const EdgeInsets.fromLTRB(11, 14, 11, 12),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      children: [
                        SizedBox(
                          height: 110,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: weekDayData.map(_weekDayCard).toList(),
                          ),
                        ),

                        const SizedBox(height: 8),

                        Text(
                          '$weekSessionCount sessions â€¢ $weekMinutes focus minutes',
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // ========================================
                  // INSIGHTS
                  // ========================================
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
                          icon: Icons.local_fire_department_outlined,
                          title: 'Current Focus Streak',
                          value: '$focusStreak days',
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.emoji_events_outlined,
                          title: 'Best Day This Week',
                          value: bestWeekDay,
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.timer_outlined,
                          title: 'Today Focus Time',
                          value: '$todayMinutes min',
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.calendar_month_outlined,
                          title: 'Month Sessions',
                          value: '$monthSessionCount',
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.analytics_outlined,
                          title: 'Average Focus / Day',
                          value:
                              '${averageMinutesPerDay.toStringAsFixed(1)} min',
                        ),

                        const Divider(height: 1),

                        _insightRow(
                          icon: Icons.trending_up_outlined,
                          title: 'Projected ${_months[monthStart.month - 1]}',
                          value: '$projectedMonthMinutes min',
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // ========================================
                  // PROJECTION INFO
                  // ========================================
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: projectedMonthMinutes >= monthlyGoal
                          ? Colors.green.withValues(alpha: 0.08)
                          : Colors.blue.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          projectedMonthMinutes >= monthlyGoal
                              ? Icons.check_circle_outline
                              : Icons.insights_outlined,
                          size: 19,
                          color: projectedMonthMinutes >= monthlyGoal
                              ? Colors.green
                              : Colors.blue,
                        ),

                        const SizedBox(width: 8),

                        Expanded(
                          child: Text(
                            projectedMonthMinutes >= monthlyGoal
                                ? 'At your current pace, you are projected to reach or exceed this month\'s Focus goal.'
                                : 'At your current pace, the projection is $projectedMonthMinutes minutes. You need $monthlyRemaining more Focus minutes to reach the monthly target.',
                            style: const TextStyle(fontSize: 10, height: 1.4),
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
// WEEK DAY DATA
// ============================================================

class _GoalDayData {
  final DateTime date;
  final int sessions;
  final int minutes;

  const _GoalDayData({
    required this.date,
    required this.sessions,
    required this.minutes,
  });
}
