import 'package:flutter/material.dart';

import '../services/focus_session_storage.dart';

class FocusTaskDetailScreen extends StatelessWidget {
  final String title;
  final int? taskId;
  final List<FocusSession> sessions;

  const FocusTaskDetailScreen({
    super.key,
    required this.title,
    required this.sessions,
    this.taskId,
  });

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

  bool _isYesterday(DateTime value) {
    final DateTime yesterday = _dateOnly(
      DateTime.now(),
    ).subtract(const Duration(days: 1));

    return _sameDay(value, yesterday);
  }

  // ============================================================
  // STATS
  // ============================================================

  int get totalMinutes {
    return sessions.fold<int>(0, (total, session) {
      return total + session.durationMinutes;
    });
  }

  int get averageMinutes {
    if (sessions.isEmpty) {
      return 0;
    }

    return (totalMinutes / sessions.length).round();
  }

  int get todayMinutes {
    return sessions.where((session) => _isToday(session.completedAt)).fold<int>(
      0,
      (total, session) {
        return total + session.durationMinutes;
      },
    );
  }

  int get thisWeekMinutes {
    final DateTime now = DateTime.now();

    final DateTime today = _dateOnly(now);

    final DateTime monday = today.subtract(Duration(days: now.weekday - 1));

    final DateTime nextMonday = monday.add(const Duration(days: 7));

    return sessions
        .where((session) {
          final DateTime date = _dateOnly(session.completedAt);

          return !date.isBefore(monday) && date.isBefore(nextMonday);
        })
        .fold<int>(0, (total, session) {
          return total + session.durationMinutes;
        });
  }

  int get activeDays {
    return sessions
        .map((session) => _dateOnly(session.completedAt))
        .toSet()
        .length;
  }

  int get streak {
    if (sessions.isEmpty) {
      return 0;
    }

    final Set<DateTime> days = sessions.map((session) {
      return _dateOnly(session.completedAt);
    }).toSet();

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

  DateTime? get firstSessionDate {
    if (sessions.isEmpty) {
      return null;
    }

    DateTime earliest = sessions.first.completedAt;

    for (final FocusSession session in sessions) {
      if (session.completedAt.isBefore(earliest)) {
        earliest = session.completedAt;
      }
    }

    return earliest;
  }

  DateTime? get lastSessionDate {
    if (sessions.isEmpty) {
      return null;
    }

    DateTime latest = sessions.first.completedAt;

    for (final FocusSession session in sessions) {
      if (session.completedAt.isAfter(latest)) {
        latest = session.completedAt;
      }
    }

    return latest;
  }

  String get bestDay {
    if (sessions.isEmpty) {
      return 'â€”';
    }

    final Map<DateTime, int> minutes = {};

    for (final FocusSession session in sessions) {
      final DateTime day = _dateOnly(session.completedAt);

      minutes[day] = (minutes[day] ?? 0) + session.durationMinutes;
    }

    DateTime? bestDate;
    int bestMinutes = -1;

    for (final MapEntry<DateTime, int> entry in minutes.entries) {
      if (entry.value > bestMinutes) {
        bestMinutes = entry.value;

        bestDate = entry.key;
      }
    }

    if (bestDate == null) {
      return 'â€”';
    }

    if (_isToday(bestDate)) {
      return 'Today';
    }

    if (_isYesterday(bestDate)) {
      return 'Yesterday';
    }

    return '${bestDate.day}/${bestDate.month}/${bestDate.year}';
  }

  // ============================================================
  // DATE FORMAT
  // ============================================================

  String _formatDate(DateTime? date) {
    if (date == null) {
      return 'â€”';
    }

    if (_isToday(date)) {
      return 'Today';
    }

    if (_isYesterday(date)) {
      return 'Yesterday';
    }

    return '${date.day}/${date.month}/${date.year}';
  }

  // ============================================================
  // STAT CARD
  // ============================================================

  Widget _statCard({
    required BuildContext context,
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
            Icon(icon, size: 21),

            const SizedBox(height: 7),

            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 2),

            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // SESSION CARD
  // ============================================================

  Widget _sessionCard(BuildContext context, FocusSession session) {
    final TimeOfDay time = TimeOfDay.fromDateTime(session.completedAt);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          child: Text(
            '${session.durationMinutes}',
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
          ),
        ),

        title: Text(
          '${session.durationMinutes} minute focus session',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),

        subtitle: Text(
          '${_formatDate(session.completedAt)} â€¢ ${time.format(context)}',
        ),

        trailing: const Icon(Icons.check_circle_outline, color: Colors.green),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final List<FocusSession> sorted = List<FocusSession>.from(sessions);

    sorted.sort((first, second) {
      return second.completedAt.compareTo(first.completedAt);
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Task Focus Report',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),

      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        children: [
          // ====================================================
          // HEADER
          // ====================================================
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
                const CircleAvatar(
                  radius: 24,
                  child: Icon(Icons.center_focus_strong_outlined),
                ),

                const SizedBox(width: 13),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 3),

                      Text(
                        '${sessions.length} ${sessions.length == 1 ? 'focus session' : 'focus sessions'} â€¢ $totalMinutes min',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ====================================================
          // STATS
          // ====================================================
          Row(
            children: [
              _statCard(
                context: context,
                title: 'Total Minutes',
                value: '$totalMinutes',
                icon: Icons.timer_outlined,
              ),

              const SizedBox(width: 8),

              _statCard(
                context: context,
                title: 'Sessions',
                value: '${sessions.length}',
                icon: Icons.center_focus_strong_outlined,
              ),
            ],
          ),

          const SizedBox(height: 8),

          Row(
            children: [
              _statCard(
                context: context,
                title: 'Avg Session',
                value: '$averageMinutes min',
                icon: Icons.av_timer_outlined,
              ),

              const SizedBox(width: 8),

              _statCard(
                context: context,
                title: 'Day Streak',
                value: '$streak',
                icon: Icons.local_fire_department_outlined,
              ),
            ],
          ),

          const SizedBox(height: 8),

          Row(
            children: [
              _statCard(
                context: context,
                title: 'Today',
                value: '$todayMinutes min',
                icon: Icons.today_outlined,
              ),

              const SizedBox(width: 8),

              _statCard(
                context: context,
                title: 'This Week',
                value: '$thisWeekMinutes min',
                icon: Icons.date_range_outlined,
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ====================================================
          // INSIGHTS
          // ====================================================
          const Text(
            'Insights',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 9),

          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(17),
            ),
            child: Column(
              children: [
                _infoRow(
                  icon: Icons.calendar_today_outlined,
                  title: 'First Focus',
                  value: _formatDate(firstSessionDate),
                ),

                const Divider(),

                _infoRow(
                  icon: Icons.update_outlined,
                  title: 'Latest Focus',
                  value: _formatDate(lastSessionDate),
                ),

                const Divider(),

                _infoRow(
                  icon: Icons.emoji_events_outlined,
                  title: 'Best Day',
                  value: bestDay,
                ),

                const Divider(),

                _infoRow(
                  icon: Icons.calendar_view_week_outlined,
                  title: 'Active Days',
                  value: '$activeDays',
                ),
              ],
            ),
          ),

          const SizedBox(height: 23),

          // ====================================================
          // SESSION HISTORY
          // ====================================================
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Session History',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),

              Text(
                '${sorted.length}',
                style: const TextStyle(color: Colors.grey),
              ),
            ],
          ),

          const SizedBox(height: 9),

          if (sorted.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 50),
              child: Center(
                child: Text(
                  'No focus sessions.',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            )
          else
            ...sorted.map((session) => _sessionCard(context, session)),
        ],
      ),
    );
  }

  Widget _infoRow({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 19),

          const SizedBox(width: 10),

          Expanded(child: Text(title)),

          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
