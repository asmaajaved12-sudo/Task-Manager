import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/focus_session_storage.dart';

import 'focus_calendar_screen.dart';
import 'focus_goals_screen.dart';
import 'focus_task_detail_screen.dart';

class FocusHistoryScreen extends StatefulWidget {
  const FocusHistoryScreen({super.key});

  @override
  State<FocusHistoryScreen> createState() => _FocusHistoryScreenState();
}

class _FocusHistoryScreenState extends State<FocusHistoryScreen> {
  bool loading = true;

  List<FocusSession> sessions = [];

  String selectedRange = '7 Days';

  static const List<String> ranges = ['7 Days', '30 Days', 'All'];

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
      sessions = loaded;
      loading = false;
    });
  }

  // ============================================================
  // NAVIGATION
  // ============================================================

  Future<void> _openCalendar() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const FocusCalendarScreen()),
    );

    await _load();
  }

  Future<void> _openGoals() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const FocusGoalsScreen()),
    );

    await _load();
  }

  // ============================================================
  // DATE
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
  // FILTER
  // ============================================================

  List<FocusSession> get filteredSessions {
    if (selectedRange == 'All') {
      return List<FocusSession>.from(sessions);
    }

    final int days = selectedRange == '30 Days' ? 30 : 7;

    final DateTime start = _dateOnly(
      DateTime.now(),
    ).subtract(Duration(days: days - 1));

    return sessions.where((session) {
      final DateTime date = _dateOnly(session.completedAt);

      return !date.isBefore(start);
    }).toList();
  }

  // ============================================================
  // STATS
  // ============================================================

  int get todaySessions {
    return sessions.where((session) => _isToday(session.completedAt)).length;
  }

  int get filteredTotalMinutes {
    return filteredSessions.fold<int>(
      0,
      (total, session) => total + session.durationMinutes,
    );
  }

  int get averageMinutes {
    if (filteredSessions.isEmpty) {
      return 0;
    }

    return (filteredTotalMinutes / filteredSessions.length).round();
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

  String get bestDay {
    if (filteredSessions.isEmpty) {
      return '—';
    }

    final Map<DateTime, int> data = {};

    for (final FocusSession session in filteredSessions) {
      final DateTime day = _dateOnly(session.completedAt);

      data[day] = (data[day] ?? 0) + session.durationMinutes;
    }

    DateTime? bestDate;
    int bestMinutes = -1;

    for (final MapEntry<DateTime, int> entry in data.entries) {
      if (entry.value > bestMinutes) {
        bestMinutes = entry.value;
        bestDate = entry.key;
      }
    }

    if (bestDate == null) {
      return '—';
    }

    if (_isToday(bestDate)) {
      return 'Today';
    }

    if (_isYesterday(bestDate)) {
      return 'Yesterday';
    }

    return '${bestDate.day}/${bestDate.month}';
  }

  // ============================================================
  // WEEKLY CHART
  // ============================================================

  List<_DayFocusData> _lastSevenDays() {
    final DateTime today = _dateOnly(DateTime.now());

    final List<_DayFocusData> result = [];

    for (int index = 6; index >= 0; index--) {
      final DateTime day = today.subtract(Duration(days: index));

      int minutes = 0;
      int count = 0;

      for (final FocusSession session in sessions) {
        if (_sameDay(session.completedAt, day)) {
          minutes += session.durationMinutes;

          count++;
        }
      }

      result.add(_DayFocusData(date: day, minutes: minutes, sessions: count));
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

  Widget _weeklyChart() {
    final List<_DayFocusData> data = _lastSevenDays();

    final int highest = data.fold<int>(0, (current, item) {
      return math.max(current, item.minutes);
    });

    final int weeklyMinutes = data.fold<int>(
      0,
      (total, item) => total + item.minutes,
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 13),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bar_chart_outlined),

              const SizedBox(width: 8),

              const Expanded(
                child: Text(
                  'Last 7 Days',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),

              Text(
                '$weeklyMinutes min',
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ],
          ),

          const SizedBox(height: 20),

          SizedBox(
            height: 155,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: data.map((item) {
                final double ratio = highest == 0 ? 0 : item.minutes / highest;

                final double barHeight = item.minutes == 0
                    ? 4
                    : math.max(8, ratio * 95).toDouble();

                return Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        item.minutes == 0 ? '' : '${item.minutes}',
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Tooltip(
                        message:
                            '${item.sessions} sessions\n${item.minutes} minutes',
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          width: 20,
                          height: barHeight,
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 7),

                      Text(
                        _weekday(item.date),
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.grey,
                        ),
                      ),

                      Text(
                        '${item.date.day}',
                        style: const TextStyle(fontSize: 9, color: Colors.grey),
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
  // TASK BREAKDOWN
  // ============================================================

  List<_TaskFocusSummary> _buildTaskBreakdown(List<FocusSession> source) {
    final Map<String, _TaskFocusSummary> result = {};

    for (final FocusSession session in source) {
      final String title = session.taskTitle?.trim().isNotEmpty == true
          ? session.taskTitle!.trim()
          : 'General Focus';

      final String key = session.taskId != null
          ? 'task:${session.taskId}'
          : 'title:${title.toLowerCase()}';

      final _TaskFocusSummary? existing = result[key];

      if (existing == null) {
        result[key] = _TaskFocusSummary(
          taskId: session.taskId,
          title: title,
          minutes: session.durationMinutes,
          sessions: 1,
          focusSessions: [session],
        );
      } else {
        result[key] = _TaskFocusSummary(
          taskId: existing.taskId,
          title: existing.title,
          minutes: existing.minutes + session.durationMinutes,
          sessions: existing.sessions + 1,
          focusSessions: [...existing.focusSessions, session],
        );
      }
    }

    final List<_TaskFocusSummary> values = result.values.toList();

    values.sort((first, second) {
      return second.minutes.compareTo(first.minutes);
    });

    return values;
  }

  List<_TaskFocusSummary> _topTaskBreakdown() {
    final List<_TaskFocusSummary> values = _buildTaskBreakdown(
      filteredSessions,
    );

    return values.length > 5 ? values.sublist(0, 5) : values;
  }

  Future<void> _openTaskReport(_TaskFocusSummary summary) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FocusTaskDetailScreen(
          title: summary.title,
          taskId: summary.taskId,
          sessions: summary.focusSessions,
        ),
      ),
    );
  }

  Widget _taskBreakdownCard() {
    final List<_TaskFocusSummary> data = _topTaskBreakdown();

    if (data.isEmpty) {
      return const SizedBox();
    }

    final int maxMinutes = data.first.minutes;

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
              Icon(Icons.assignment_outlined),

              SizedBox(width: 8),

              Expanded(
                child: Text(
                  'Top Focus Tasks',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),

              Icon(Icons.touch_app_outlined, size: 17, color: Colors.grey),
            ],
          ),

          const SizedBox(height: 10),

          ...data.map((item) {
            final double progress = maxMinutes == 0
                ? 0
                : item.minutes / maxMinutes;

            return InkWell(
              onTap: () {
                _openTaskReport(item);
              },
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),

                        const SizedBox(width: 8),

                        Text(
                          '${item.minutes} min',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const Icon(Icons.chevron_right, size: 18),
                      ],
                    ),

                    const SizedBox(height: 5),

                    LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(20),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      '${item.sessions} ${item.sessions == 1 ? 'session' : 'sessions'}',
                      style: const TextStyle(color: Colors.grey, fontSize: 10),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  // ============================================================
  // GROUP HISTORY
  // ============================================================

  String _groupName(FocusSession session) {
    if (_isToday(session.completedAt)) {
      return 'Today';
    }

    if (_isYesterday(session.completedAt)) {
      return 'Yesterday';
    }

    return 'Earlier';
  }

  Map<String, List<FocusSession>> _groupedSessions() {
    final Map<String, List<FocusSession>> groups = {
      'Today': [],
      'Yesterday': [],
      'Earlier': [],
    };

    for (final FocusSession session in filteredSessions) {
      groups[_groupName(session)]!.add(session);
    }

    return groups;
  }

  // ============================================================
  // DELETE
  // ============================================================

  Future<void> _deleteSession(FocusSession session) async {
    await FocusSessionStorage.deleteSession(session.id);

    await _load();

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Focus session deleted.')));
  }

  Future<void> _clearHistory() async {
    if (sessions.isEmpty) {
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.delete_sweep_outlined, color: Colors.red),
          title: const Text('Clear Focus History?'),
          content: Text(
            'Permanently delete all ${sessions.length} focus sessions?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),

            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Clear'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    await FocusSessionStorage.clearHistory();

    await _load();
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

  Widget _sessionCard(FocusSession session) {
    final TimeOfDay time = TimeOfDay.fromDateTime(session.completedAt);

    final String title = session.taskTitle?.trim().isNotEmpty == true
        ? session.taskTitle!
        : 'General Focus Session';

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
          '${session.durationMinutes} min • ${time.format(context)} • '
          '${session.completedAt.day}/${session.completedAt.month}/${session.completedAt.year}',
        ),

        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'report') {
              final List<_TaskFocusSummary> all = _buildTaskBreakdown(sessions);

              final String wantedTitle =
                  session.taskTitle?.trim().isNotEmpty == true
                  ? session.taskTitle!.trim()
                  : 'General Focus';

              for (final _TaskFocusSummary item in all) {
                final bool sameId =
                    session.taskId != null && item.taskId == session.taskId;

                final bool sameGeneral =
                    session.taskId == null &&
                    item.taskId == null &&
                    item.title.toLowerCase() == wantedTitle.toLowerCase();

                if (sameId || sameGeneral) {
                  _openTaskReport(item);

                  break;
                }
              }
            }

            if (value == 'delete') {
              _deleteSession(session);
            }
          },
          itemBuilder: (context) {
            return const [
              PopupMenuItem<String>(
                value: 'report',
                child: Row(
                  children: [
                    Icon(Icons.insights_outlined),
                    SizedBox(width: 9),
                    Text('Task Report'),
                  ],
                ),
              ),

              PopupMenuDivider(),

              PopupMenuItem<String>(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline, color: Colors.red),
                    SizedBox(width: 9),
                    Text('Delete', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ];
          },
        ),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final List<FocusSession> filtered = filteredSessions;

    final Map<String, List<FocusSession>> groups = _groupedSessions();

    final bool hasBreakdown = _topTaskBreakdown().isNotEmpty;

    const List<String> groupOrder = ['Today', 'Yesterday', 'Earlier'];

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Focus Analytics',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),

        actions: [
          IconButton(
            tooltip: 'Focus Goals',
            onPressed: _openGoals,
            icon: const Icon(Icons.flag_outlined),
          ),

          IconButton(
            tooltip: 'Focus Calendar',
            onPressed: _openCalendar,
            icon: const Icon(Icons.calendar_month_outlined),
          ),

          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'clear') {
                _clearHistory();
              }
            },
            itemBuilder: (context) {
              return const [
                PopupMenuItem<String>(
                  value: 'clear',
                  child: Row(
                    children: [
                      Icon(Icons.delete_sweep_outlined, color: Colors.red),
                      SizedBox(width: 9),
                      Text('Clear History'),
                    ],
                  ),
                ),
              ];
            },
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
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: ranges.map((range) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 7),
                          child: ChoiceChip(
                            label: Text(range),
                            selected: selectedRange == range,
                            onSelected: (_) {
                              setState(() {
                                selectedRange = range;
                              });
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),

                  const SizedBox(height: 15),

                  // ========================================
                  // STATS
                  // ========================================
                  Row(
                    children: [
                      _statCard(
                        title: 'Today',
                        value: '$todaySessions',
                        icon: Icons.today_outlined,
                      ),

                      const SizedBox(width: 8),

                      _statCard(
                        title: 'Selected Range',
                        value: '${filtered.length}',
                        icon: Icons.center_focus_strong_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  Row(
                    children: [
                      _statCard(
                        title: 'Focus Minutes',
                        value: '$filteredTotalMinutes',
                        icon: Icons.timer_outlined,
                      ),

                      const SizedBox(width: 8),

                      _statCard(
                        title: 'Avg Session',
                        value: '$averageMinutes min',
                        icon: Icons.av_timer_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  Row(
                    children: [
                      _statCard(
                        title: 'Day Streak',
                        value: '$streak',
                        icon: Icons.local_fire_department_outlined,
                      ),

                      const SizedBox(width: 8),

                      _statCard(
                        title: 'Best Day',
                        value: bestDay,
                        icon: Icons.emoji_events_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 18),

                  // ========================================
                  // GOALS
                  // ========================================
                  SizedBox(
                    height: 52,
                    child: FilledButton.tonalIcon(
                      onPressed: _openGoals,
                      icon: const Icon(Icons.flag_outlined),
                      label: const Text('Goals & Achievements'),
                    ),
                  ),

                  const SizedBox(height: 9),

                  SizedBox(
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: _openCalendar,
                      icon: const Icon(Icons.calendar_month_outlined),
                      label: const Text('Open Focus Calendar'),
                    ),
                  ),

                  const SizedBox(height: 14),

                  _weeklyChart(),

                  if (hasBreakdown) ...[
                    const SizedBox(height: 14),

                    _taskBreakdownCard(),
                  ],

                  const SizedBox(height: 22),

                  // ========================================
                  // HISTORY
                  // ========================================
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Session History',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      Text(
                        '${filtered.length}',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  if (filtered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 55),
                      child: Text(
                        sessions.isEmpty
                            ? 'No focus sessions yet.'
                            : 'No sessions in this range.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.grey),
                      ),
                    )
                  else
                    ...groupOrder.expand((group) {
                      final List<FocusSession> groupSessions =
                          groups[group] ?? [];

                      if (groupSessions.isEmpty) {
                        return <Widget>[];
                      }

                      return <Widget>[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(2, 12, 2, 8),
                          child: Text(
                            '$group (${groupSessions.length})',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),

                        ...groupSessions.map(_sessionCard),
                      ];
                    }),
                ],
              ),
            ),
    );
  }
}

// ============================================================
// WEEK DATA
// ============================================================

class _DayFocusData {
  final DateTime date;
  final int minutes;
  final int sessions;

  const _DayFocusData({
    required this.date,
    required this.minutes,
    required this.sessions,
  });
}

// ============================================================
// TASK SUMMARY
// ============================================================

class _TaskFocusSummary {
  final int? taskId;
  final String title;

  final int minutes;
  final int sessions;

  final List<FocusSession> focusSessions;

  const _TaskFocusSummary({
    required this.taskId,
    required this.title,
    required this.minutes,
    required this.sessions,
    required this.focusSessions,
  });
}
