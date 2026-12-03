import 'package:flutter/material.dart';

import '../services/focus_session_storage.dart';

class FocusCalendarScreen extends StatefulWidget {
  const FocusCalendarScreen({super.key});

  @override
  State<FocusCalendarScreen> createState() => _FocusCalendarScreenState();
}

class _FocusCalendarScreenState extends State<FocusCalendarScreen> {
  bool loading = true;

  List<FocusSession> sessions = [];

  late DateTime displayedMonth;
  late DateTime selectedDate;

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

  static const List<String> weekdays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    final DateTime now = DateTime.now();

    selectedDate = DateTime(now.year, now.month, now.day);

    displayedMonth = DateTime(now.year, now.month, 1);

    _load();
  }

  Future<void> _load() async {
    final List<FocusSession> loaded = await FocusSessionStorage.getSessions();

    if (!mounted) {
      return;
    }

    setState(() {
      sessions = loaded;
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

  bool _isToday(DateTime value) {
    return _sameDay(value, DateTime.now());
  }

  int _daysInMonth(DateTime month) {
    return DateTime(month.year, month.month + 1, 0).day;
  }

  // ============================================================
  // DAY DATA
  // ============================================================

  List<FocusSession> _sessionsForDay(DateTime day) {
    return sessions.where((session) {
      return _sameDay(session.completedAt, day);
    }).toList()..sort((first, second) {
      return second.completedAt.compareTo(first.completedAt);
    });
  }

  int _minutesForDay(DateTime day) {
    return _sessionsForDay(day).fold<int>(0, (total, session) {
      return total + session.durationMinutes;
    });
  }

  // ============================================================
  // MONTH DATA
  // ============================================================

  List<FocusSession> get _monthSessions {
    return sessions.where((session) {
      return session.completedAt.year == displayedMonth.year &&
          session.completedAt.month == displayedMonth.month;
    }).toList();
  }

  int get _monthMinutes {
    return _monthSessions.fold<int>(0, (total, session) {
      return total + session.durationMinutes;
    });
  }

  int get _monthActiveDays {
    return _monthSessions
        .map((session) {
          return _dateOnly(session.completedAt);
        })
        .toSet()
        .length;
  }

  int get _monthHighestDayMinutes {
    int highest = 0;

    final int days = _daysInMonth(displayedMonth);

    for (int day = 1; day <= days; day++) {
      final int minutes = _minutesForDay(
        DateTime(displayedMonth.year, displayedMonth.month, day),
      );

      if (minutes > highest) {
        highest = minutes;
      }
    }

    return highest;
  }

  String get _bestMonthDay {
    if (_monthSessions.isEmpty) {
      return 'â€”';
    }

    int highest = -1;
    DateTime? best;

    final int days = _daysInMonth(displayedMonth);

    for (int day = 1; day <= days; day++) {
      final DateTime date = DateTime(
        displayedMonth.year,
        displayedMonth.month,
        day,
      );

      final int minutes = _minutesForDay(date);

      if (minutes > highest) {
        highest = minutes;
        best = date;
      }
    }

    if (best == null || highest <= 0) {
      return 'â€”';
    }

    return '${best.day} ${monthNames[best.month - 1]}';
  }

  // ============================================================
  // MONTH NAVIGATION
  // ============================================================

  void _previousMonth() {
    setState(() {
      displayedMonth = DateTime(
        displayedMonth.year,
        displayedMonth.month - 1,
        1,
      );

      selectedDate = DateTime(displayedMonth.year, displayedMonth.month, 1);
    });
  }

  void _nextMonth() {
    setState(() {
      displayedMonth = DateTime(
        displayedMonth.year,
        displayedMonth.month + 1,
        1,
      );

      selectedDate = DateTime(displayedMonth.year, displayedMonth.month, 1);
    });
  }

  void _goToday() {
    final DateTime now = DateTime.now();

    setState(() {
      displayedMonth = DateTime(now.year, now.month, 1);

      selectedDate = DateTime(now.year, now.month, now.day);
    });
  }

  // ============================================================
  // INTENSITY
  // ============================================================

  Color _dayColor(BuildContext context, int minutes, bool selected) {
    final Color primary = Theme.of(context).colorScheme.primary;

    if (selected) {
      return primary;
    }

    if (minutes <= 0) {
      return Theme.of(context).colorScheme.surfaceContainerHighest;
    }

    final int highest = _monthHighestDayMinutes;

    if (highest <= 0) {
      return primary.withValues(alpha: 0.10);
    }

    final double ratio = minutes / highest;

    if (ratio >= 0.75) {
      return primary.withValues(alpha: 0.75);
    }

    if (ratio >= 0.50) {
      return primary.withValues(alpha: 0.55);
    }

    if (ratio >= 0.25) {
      return primary.withValues(alpha: 0.35);
    }

    return primary.withValues(alpha: 0.18);
  }

  // ============================================================
  // MONTH SUMMARY CARD
  // ============================================================

  Widget _statCard({
    required String title,
    required String value,
    required IconData icon,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          children: [
            Icon(icon, size: 20),

            const SizedBox(height: 6),

            Text(
              value,
              maxLines: 1,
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

  // ============================================================
  // CALENDAR
  // ============================================================

  Widget _calendar() {
    final DateTime firstDay = DateTime(
      displayedMonth.year,
      displayedMonth.month,
      1,
    );

    // Monday = 0
    final int leadingEmpty = firstDay.weekday - 1;

    final int days = _daysInMonth(displayedMonth);

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(19),
      ),
      child: Column(
        children: [
          Row(
            children: weekdays.map((day) {
              return Expanded(
                child: Center(
                  child: Text(
                    day,
                    style: const TextStyle(
                      fontSize: 10,
                      color: Colors.grey,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 8),

          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              crossAxisSpacing: 5,
              mainAxisSpacing: 5,
              childAspectRatio: 0.88,
            ),
            itemCount: 42,
            itemBuilder: (context, index) {
              final int dayNumber = index - leadingEmpty + 1;

              if (dayNumber < 1 || dayNumber > days) {
                return const SizedBox();
              }

              final DateTime day = DateTime(
                displayedMonth.year,
                displayedMonth.month,
                dayNumber,
              );

              final int minutes = _minutesForDay(day);

              final int sessionCount = _sessionsForDay(day).length;

              final bool selected = _sameDay(day, selectedDate);

              final bool today = _isToday(day);

              final Color color = _dayColor(context, minutes, selected);

              final Color textColor = selected || minutes > 0 && color.a > 0.45
                  ? Colors.white
                  : Theme.of(context).colorScheme.onSurface;

              return InkWell(
                onTap: () {
                  setState(() {
                    selectedDate = day;
                  });
                },
                borderRadius: BorderRadius.circular(11),
                child: Container(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(11),
                    border: today && !selected
                        ? Border.all(
                            color: Theme.of(context).colorScheme.primary,
                            width: 1.5,
                          )
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$dayNumber',
                        style: TextStyle(
                          color: textColor,
                          fontWeight: selected || today
                              ? FontWeight.bold
                              : FontWeight.w500,
                        ),
                      ),

                      if (minutes > 0) ...[
                        const SizedBox(height: 2),

                        Text(
                          '$minutes m',
                          style: TextStyle(fontSize: 7, color: textColor),
                        ),

                        Text(
                          '$sessionCount',
                          style: TextStyle(fontSize: 7, color: textColor),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SELECTED DAY
  // ============================================================

  Widget _selectedDaySummary() {
    final List<FocusSession> daySessions = _sessionsForDay(selectedDate);

    final int minutes = daySessions.fold<int>(
      0,
      (total, session) => total + session.durationMinutes,
    );

    final int average = daySessions.isEmpty
        ? 0
        : (minutes / daySessions.length).round();

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).colorScheme.primaryContainer.withValues(alpha: 0.40),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.calendar_today_outlined),

              const SizedBox(width: 8),

              Expanded(
                child: Text(
                  _isToday(selectedDate)
                      ? 'Today'
                      : '${selectedDate.day} ${monthNames[selectedDate.month - 1]} ${selectedDate.year}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 13),

          Row(
            children: [
              _smallSummary(title: 'Sessions', value: '${daySessions.length}'),

              const SizedBox(width: 8),

              _smallSummary(title: 'Minutes', value: '$minutes'),

              const SizedBox(width: 8),

              _smallSummary(title: 'Average', value: '$average'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _smallSummary({required String title, required String value}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),

            Text(
              title,
              style: const TextStyle(fontSize: 9, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // SESSION CARD
  // ============================================================

  Widget _sessionCard(FocusSession session) {
    final TimeOfDay time = TimeOfDay.fromDateTime(session.completedAt);

    final String title = session.taskTitle?.trim().isNotEmpty == true
        ? session.taskTitle!
        : 'General Focus';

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
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),

        subtitle: Text(
          '${session.durationMinutes} min â€¢ ${time.format(context)}',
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
    final List<FocusSession> selectedSessions = _sessionsForDay(selectedDate);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Focus Calendar',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),

        actions: [TextButton(onPressed: _goToday, child: const Text('Today'))],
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
                  // MONTH HEADER
                  // ========================================
                  Row(
                    children: [
                      IconButton.outlined(
                        onPressed: _previousMonth,
                        icon: const Icon(Icons.chevron_left),
                      ),

                      Expanded(
                        child: Text(
                          '${monthNames[displayedMonth.month - 1]} ${displayedMonth.year}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      IconButton.outlined(
                        onPressed: _nextMonth,
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // ========================================
                  // MONTH SUMMARY
                  // ========================================
                  Row(
                    children: [
                      _statCard(
                        title: 'Sessions',
                        value: '${_monthSessions.length}',
                        icon: Icons.center_focus_strong_outlined,
                      ),

                      const SizedBox(width: 7),

                      _statCard(
                        title: 'Minutes',
                        value: '$_monthMinutes',
                        icon: Icons.timer_outlined,
                      ),

                      const SizedBox(width: 7),

                      _statCard(
                        title: 'Active Days',
                        value: '$_monthActiveDays',
                        icon: Icons.calendar_view_month_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.emoji_events_outlined, size: 19),

                        const SizedBox(width: 8),

                        const Expanded(child: Text('Best Focus Day')),

                        Text(
                          _bestMonthDay,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 15),

                  // ========================================
                  // HEATMAP
                  // ========================================
                  _calendar(),

                  const SizedBox(height: 15),

                  _selectedDaySummary(),

                  const SizedBox(height: 22),

                  // ========================================
                  // SELECTED DAY HISTORY
                  // ========================================
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Day Sessions',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      Text(
                        '${selectedSessions.length}',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  if (selectedSessions.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Column(
                        children: [
                          Icon(
                            Icons.event_busy_outlined,
                            size: 55,
                            color: Colors.grey,
                          ),

                          SizedBox(height: 10),

                          Text(
                            'No focus sessions on this day.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    )
                  else
                    ...selectedSessions.map(_sessionCard),
                ],
              ),
            ),
    );
  }
}
