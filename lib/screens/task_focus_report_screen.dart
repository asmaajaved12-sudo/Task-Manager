import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../services/focus_session_storage.dart';

class TaskFocusReportScreen extends StatefulWidget {
  final TaskModel task;

  const TaskFocusReportScreen({super.key, required this.task});

  @override
  State<TaskFocusReportScreen> createState() => _TaskFocusReportScreenState();
}

class _TaskFocusReportScreenState extends State<TaskFocusReportScreen> {
  bool loading = true;

  List<FocusSession> sessions = [];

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

  // ============================================================
  // LOAD
  // ============================================================

  Future<void> _load() async {
    final List<FocusSession> all = await FocusSessionStorage.getSessions();

    final List<FocusSession> filtered = all.where((session) {
      return session.taskId == widget.task.notificationId;
    }).toList();

    filtered.sort((first, second) {
      return second.completedAt.compareTo(first.completedAt);
    });

    if (!mounted) {
      return;
    }

    setState(() {
      sessions = filtered;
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
  // BASIC STATS
  // ============================================================

  int get totalSessions => sessions.length;

  int get totalMinutes {
    return sessions.fold<int>(0, (total, session) {
      return total + session.durationMinutes;
    });
  }

  String get totalTimeText {
    final int hours = totalMinutes ~/ 60;

    final int minutes = totalMinutes % 60;

    if (hours == 0) {
      return '$minutes min';
    }

    if (minutes == 0) {
      return '${hours}h';
    }

    return '${hours}h ${minutes}m';
  }

  double get averageMinutes {
    if (sessions.isEmpty) {
      return 0;
    }

    return totalMinutes / sessions.length;
  }

  int get longestSession {
    int longest = 0;

    for (final FocusSession session in sessions) {
      if (session.durationMinutes > longest) {
        longest = session.durationMinutes;
      }
    }

    return longest;
  }

  int get activeDays {
    return sessions
        .map((session) => _dateOnly(session.completedAt))
        .toSet()
        .length;
  }

  // ============================================================
  // PERIOD STATS
  // ============================================================

  List<FocusSession> get thisWeekSessions {
    return sessions.where((session) {
      return _insideRange(session.completedAt, weekStart, weekEndExclusive);
    }).toList();
  }

  int get thisWeekMinutes {
    return thisWeekSessions.fold<int>(0, (total, session) {
      return total + session.durationMinutes;
    });
  }

  List<FocusSession> get thisMonthSessions {
    return sessions.where((session) {
      return _insideRange(session.completedAt, monthStart, nextMonthStart);
    }).toList();
  }

  int get thisMonthMinutes {
    return thisMonthSessions.fold<int>(0, (total, session) {
      return total + session.durationMinutes;
    });
  }

  // ============================================================
  // STREAK
  // ============================================================

  int get currentStreak {
    final Set<DateTime> days = sessions
        .map((session) => _dateOnly(session.completedAt))
        .toSet();

    if (days.isEmpty) {
      return 0;
    }

    DateTime cursor = today;

    if (!days.contains(cursor)) {
      final DateTime yesterday = cursor.subtract(const Duration(days: 1));

      if (!days.contains(yesterday)) {
        return 0;
      }

      cursor = yesterday;
    }

    int streak = 0;

    while (days.contains(cursor)) {
      streak++;

      cursor = cursor.subtract(const Duration(days: 1));
    }

    return streak;
  }

  // ============================================================
  // BEST DAY
  // ============================================================

  String get bestDay {
    if (sessions.isEmpty) {
      return 'â€”';
    }

    final Map<DateTime, int> minutes = {};

    for (final FocusSession session in sessions) {
      final DateTime day = _dateOnly(session.completedAt);

      minutes[day] = (minutes[day] ?? 0) + session.durationMinutes;
    }

    DateTime? best;
    int bestMinutes = 0;

    for (final MapEntry<DateTime, int> entry in minutes.entries) {
      if (entry.value > bestMinutes) {
        bestMinutes = entry.value;

        best = entry.key;
      }
    }

    if (best == null) {
      return 'â€”';
    }

    return '${_dateText(best)} â€¢ '
        '$bestMinutes min';
  }

  // ============================================================
  // 7 DAY DATA
  // ============================================================

  List<_TaskFocusDayData> get recentDays {
    final List<_TaskFocusDayData> result = [];

    for (int offset = 6; offset >= 0; offset--) {
      final DateTime day = today.subtract(Duration(days: offset));

      int minutes = 0;
      int sessionCount = 0;

      for (final FocusSession session in sessions) {
        if (_sameDay(session.completedAt, day)) {
          sessionCount++;

          minutes += session.durationMinutes;
        }
      }

      result.add(
        _TaskFocusDayData(date: day, sessions: sessionCount, minutes: minutes),
      );
    }

    return result;
  }

  int get recentMaxMinutes {
    int highest = 0;

    for (final _TaskFocusDayData day in recentDays) {
      if (day.minutes > highest) {
        highest = day.minutes;
      }
    }

    return highest;
  }

  // ============================================================
  // DATE TEXT
  // ============================================================

  String _dateText(DateTime value) {
    return '${value.day} '
        '${_months[value.month - 1]} '
        '${value.year}';
  }

  String _dateTimeText(DateTime value) {
    final int hour = value.hour == 0
        ? 12
        : value.hour > 12
        ? value.hour - 12
        : value.hour;

    final String minute = value.minute.toString().padLeft(2, '0');

    final String period = value.hour >= 12 ? 'PM' : 'AM';

    return '${_dateText(value)} â€¢ '
        '$hour:$minute $period';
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
            Icon(icon, size: 20),

            const SizedBox(height: 6),

            Text(
              value,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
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

  // ============================================================
  // DETAIL ROW
  // ============================================================

  Widget _detailRow({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18),

          const SizedBox(width: 9),

          Expanded(child: Text(title)),

          const SizedBox(width: 10),

          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // DAY BAR
  // ============================================================

  Widget _dayBar(_TaskFocusDayData day) {
    final int max = recentMaxMinutes;

    final double progress = max <= 0 ? 0 : day.minutes / max;

    final bool isToday = _sameDay(day.date, today);

    return Expanded(
      child: Column(
        children: [
          SizedBox(
            height: 90,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                heightFactor: progress <= 0
                    ? 0.04
                    : progress.clamp(0.08, 1.0).toDouble(),
                child: Container(
                  width: 22,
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

          const SizedBox(height: 5),

          Text(
            _weekdays[day.date.weekday - 1],
            style: TextStyle(
              fontSize: 9,
              fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
            ),
          ),

          Text(
            '${day.minutes}',
            style: const TextStyle(color: Colors.grey, fontSize: 8),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SESSION CARD
  // ============================================================

  Widget _sessionCard(FocusSession session) {
    return Card(
      margin: const EdgeInsets.only(bottom: 7),
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.timer_outlined)),

        title: Text(
          '${session.durationMinutes} min Focus',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),

        subtitle: Text(
          _dateTimeText(session.completedAt),
          style: const TextStyle(fontSize: 10),
        ),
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
          'Task Focus Report',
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
                          Icons.center_focus_strong_outlined,
                          size: 38,
                        ),

                        const SizedBox(width: 12),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.task.title,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),

                              const SizedBox(height: 3),

                              Text(
                                '${widget.task.category} â€¢ ${widget.task.priority}',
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
                  ),

                  const SizedBox(height: 14),

                  // ============================================
                  // TOTALS
                  // ============================================
                  Row(
                    children: [
                      _statCard(
                        title: 'Sessions',
                        value: '$totalSessions',
                        icon: Icons.play_circle_outline,
                      ),

                      const SizedBox(width: 8),

                      _statCard(
                        title: 'Total Focus',
                        value: totalTimeText,
                        icon: Icons.timer_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  Row(
                    children: [
                      _statCard(
                        title: 'Average',
                        value: '${averageMinutes.toStringAsFixed(1)} min',
                        icon: Icons.analytics_outlined,
                      ),

                      const SizedBox(width: 8),

                      _statCard(
                        title: 'Active Days',
                        value: '$activeDays',
                        icon: Icons.event_available_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // ============================================
                  // RECORDS
                  // ============================================
                  const Text(
                    'Task Focus Records',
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
                        _detailRow(
                          icon: Icons.local_fire_department_outlined,
                          title: 'Current Streak',
                          value: '$currentStreak days',
                        ),

                        const Divider(height: 1),

                        _detailRow(
                          icon: Icons.hourglass_bottom_outlined,
                          title: 'Longest Session',
                          value: '$longestSession min',
                        ),

                        const Divider(height: 1),

                        _detailRow(
                          icon: Icons.emoji_events_outlined,
                          title: 'Best Focus Day',
                          value: bestDay,
                        ),

                        const Divider(height: 1),

                        _detailRow(
                          icon: Icons.view_week_outlined,
                          title: 'This Week',
                          value:
                              '${thisWeekSessions.length} sessions â€¢ $thisWeekMinutes min',
                        ),

                        const Divider(height: 1),

                        _detailRow(
                          icon: Icons.calendar_month_outlined,
                          title: 'This Month',
                          value:
                              '${thisMonthSessions.length} sessions â€¢ $thisMonthMinutes min',
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // ============================================
                  // 7 DAYS
                  // ============================================
                  const Text(
                    'Last 7 Days',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 9),

                  Container(
                    padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Column(
                      children: [
                        SizedBox(
                          height: 120,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: recentDays.map(_dayBar).toList(),
                          ),
                        ),

                        const SizedBox(height: 6),

                        const Text(
                          'Minutes focused per day',
                          style: TextStyle(color: Colors.grey, fontSize: 9),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // ============================================
                  // HISTORY
                  // ============================================
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'All Sessions',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      Text(
                        '$totalSessions',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),

                  const SizedBox(height: 9),

                  if (sessions.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 50),
                      child: Column(
                        children: [
                          Icon(
                            Icons.hourglass_empty_outlined,
                            size: 60,
                            color: Colors.grey,
                          ),

                          SizedBox(height: 10),

                          Text(
                            'No Focus Data Yet',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          SizedBox(height: 4),

                          Text(
                            'Complete a Focus session with this task selected.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey, fontSize: 10),
                          ),
                        ],
                      ),
                    )
                  else
                    ...sessions.map(_sessionCard),

                  const SizedBox(height: 12),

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
                            'This report is read-only. It uses Focus sessions whose task ID matches this task notification ID.',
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

class _TaskFocusDayData {
  final DateTime date;
  final int sessions;
  final int minutes;

  const _TaskFocusDayData({
    required this.date,
    required this.sessions,
    required this.minutes,
  });
}
